#pragma once
// 每根运动骨骼单独建立三角网格加速结构，快门子帧复用几何，只更新世界变换。
struct RayScene {
    id<MTLDevice> device;
    NSMutableArray<id<MTLAccelerationStructure>>* bottom;
    id<MTLAccelerationStructure> scene;
    MTLInstanceAccelerationStructureDescriptor* descriptor;
    Buf scratch, starts, indices;
    vector<uint32_t> bones;

    void prepare(id<MTLDevice> dev,id<MTLCommandQueue> queue,Buf vertices,const Model& mesh) {
        device=dev;
        if(!dev.supportsRaytracing)fail("本机不支持 Metal 光线追踪");
        std::array<vector<uint32_t>,trainEnd> groups;
        for(size_t i=0;i<mesh.indices.size();i+=3){
            auto a=mesh.indices[i],b=mesh.indices[i+1],c=mesh.indices[i+2];
            int bone=int(mesh.verts[a].pos.w)>>6;
            if(simd_length_squared(cross(v(mesh.verts[b].pos)-v(mesh.verts[a].pos),v(mesh.verts[c].pos)-v(mesh.verts[a].pos)))<1.e-15f)continue;
            groups[bone].insert(groups[bone].end(),{a,b,c});
        }
        vector<uint32_t> offsets,all;
        for(int j=0;j<trainEnd;j++){
            if(groups[j].empty())continue;
            while(all.size()%64)all.push_back(0);
            offsets.push_back(all.size());bones.push_back(j);
            all.insert(all.end(),groups[j].begin(),groups[j].end());
        }
        indices=[dev newBufferWithBytes:all.data() length:all.size()*4 options:MTLResourceStorageModeShared];
        starts=[dev newBufferWithBytes:offsets.data() length:offsets.size()*4 options:MTLResourceStorageModeShared];

        bottom=[NSMutableArray new];
        CB init=[queue commandBuffer];
        auto encoder=[init accelerationStructureCommandEncoder];
        for(int k=0;k<bones.size();k++){
            auto tri=[MTLAccelerationStructureTriangleGeometryDescriptor descriptor];
            tri.vertexBuffer=vertices;tri.vertexStride=sizeof(Vertex);
            tri.vertexFormat=MTLAttributeFormatFloat3;
            tri.indexBuffer=indices;tri.indexType=MTLIndexTypeUInt32;
            tri.indexBufferOffset=offsets[k]*sizeof(uint32_t);tri.opaque=YES;
            tri.triangleCount=groups[bones[k]].size()/3;
            auto desc=[MTLPrimitiveAccelerationStructureDescriptor descriptor];
            desc.geometryDescriptors=@[tri];
            auto sz=[dev accelerationStructureSizesWithDescriptor:desc];
            auto blas=[dev newAccelerationStructureWithSize:sz.accelerationStructureSize];
            Buf work=[dev newBufferWithLength:sz.buildScratchBufferSize options:MTLResourceStorageModePrivate];
            [encoder buildAccelerationStructure:blas descriptor:desc scratchBuffer:work scratchBufferOffset:0];
            [bottom addObject:blas];
        }
        [encoder endEncoding];
        [init commit];[init waitUntilCompleted];
        if(init.error)fail(init.error.localizedDescription.UTF8String);
        descriptor=[MTLInstanceAccelerationStructureDescriptor descriptor];
        descriptor.instancedAccelerationStructures=bottom;
        descriptor.instanceCount=bones.size();
        auto sz=[dev accelerationStructureSizesWithDescriptor:descriptor];
        scene=[dev newAccelerationStructureWithSize:sz.accelerationStructureSize];
        scratch=[dev newBufferWithLength:sz.buildScratchBufferSize options:MTLResourceStorageModePrivate];
        fprintf(stderr,"[render 影片渲染] %zu 组动态光追实例\n",bones.size());
    }

    template<class T> void update(CB cmd,const T& pose) {
        vector<MTLAccelerationStructureInstanceDescriptor> transforms(bones.size());
        for(int k=0;k<bones.size();k++){
            auto& instance=transforms[k];
            instance.accelerationStructureIndex=k;instance.mask=0xff;
            instance.options=MTLAccelerationStructureInstanceOptionOpaque;
            instance.intersectionFunctionTableOffset=0;
            for(int j=0;j<4;j++){
                Q col=pose[bones[k]].columns[j];
                instance.transformationMatrix.columns[j]=MTLPackedFloat3Make(col.x,col.y,col.z);
            }
        }
        descriptor.instanceDescriptorBuffer=[device newBufferWithBytes:transforms.data() length:transforms.size()*sizeof(transforms[0]) options:MTLResourceStorageModeShared];
        auto encoder=[cmd accelerationStructureCommandEncoder];
        [encoder buildAccelerationStructure:scene descriptor:descriptor scratchBuffer:scratch scratchBufferOffset:0];
        [encoder endEncoding];
    }

    void bind(Compute e,Buf vertices) {
        [e setAccelerationStructure:scene atBufferIndex:2];
        [e setBuffer:vertices offset:0 atIndex:3];
        [e setBuffer:indices offset:0 atIndex:4];
        [e setBuffer:starts offset:0 atIndex:5];
        for(id<MTLAccelerationStructure> part in bottom)[e useResource:part usage:MTLResourceUsageRead];
    }
};
