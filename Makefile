CXX := xcrun clang++
CXXFLAGS := -O3 -std=c++20 -Wno-c++11-narrowing -MMD -MP
.DEFAULT_GOAL := build/sea

# 支持直接在全新的检出目录编译，避免依赖仓库里的本机生成物。
build:
	mkdir -p build

FILES := $(wildcard src/*.cpp)
OBJ := $(patsubst src/%.cpp,build/%.o,$(FILES)) build/Renderer.o
build/sea: $(OBJ)
	$(CXX) $^ -framework Foundation -framework CoreGraphics -framework CoreText -framework ImageIO -framework Metal -lz -o $@
build/%.o: src/%.cpp | build
	$(CXX) $(CXXFLAGS) -c $< -o $@
build/Renderer.o: src/Renderer.mm | build
	$(CXX) $(CXXFLAGS) -fobjc-arc -c $< -o $@
-include $(OBJ:.o=.d)

build/surge: $(filter-out build/Renderer.o,$(OBJ)) build/Break.o
	$(CXX) $^ -framework Foundation -framework Metal -lz -o $@
build/Break.o: src/Break.mm | build
	$(CXX) $(CXXFLAGS) -fobjc-arc -c $< -o $@
-include build/Break.d

build/verify: quality/Verify.cpp quality/Contact.hpp $(filter-out build/Renderer.o,$(OBJ))
	$(CXX) $(CXXFLAGS) -Isrc $(filter-out %.hpp,$^) -o $@

# 过肩后两组臂甲会交换前后关系，近景和远景的装甲都须检查。
build/verify-orbit: quality/CheckOrbit.cpp quality/Contact.hpp $(filter-out build/Renderer.o,$(OBJ))
	$(CXX) $(CXXFLAGS) -Isrc $(filter-out %.hpp,$^) -o $@

build/wetfilm: $(filter-out build/Renderer.o,$(OBJ)) build/Runoff.o
	$(CXX) $^ -framework Foundation -framework Metal -lz -o $@
build/Runoff.o: src/Runoff.mm | build
	$(CXX) $(CXXFLAGS) -fobjc-arc -c $< -o $@
-include build/Runoff.d

build/meter: quality/Meter.mm | build
	$(CXX) $(CXXFLAGS) -fobjc-arc $< -framework Foundation -framework CoreGraphics -framework ImageIO -o $@

build/export-model: quality/Export.mm quality/Coating.hpp src/Insignia.hpp $(filter-out build/Renderer.o,$(OBJ))
	$(CXX) $(CXXFLAGS) -Isrc -fobjc-arc $(filter-out %.hpp,$^) -framework Foundation -framework CoreText -framework CoreGraphics -framework ImageIO -o $@

build/marks: quality/Marks.cpp $(filter-out build/Renderer.o,$(OBJ))
	$(CXX) $(CXXFLAGS) -Isrc $^ -o $@

build/framing: quality/Framing.cpp $(filter-out build/Renderer.o,$(OBJ))
	$(CXX) $(CXXFLAGS) -Isrc $^ -o $@

build/grasp: quality/Grasp.cpp quality/Contact.hpp $(filter-out build/Renderer.o,$(OBJ))
	$(CXX) $(CXXFLAGS) -Isrc $(filter-out %.hpp,$^) -o $@

build/probe: quality/Probe.cpp $(filter-out build/Renderer.o,$(OBJ))
	$(CXX) $(CXXFLAGS) -Isrc $^ -o $@

build/beacon: quality/Beacon.mm | build
	$(CXX) $(CXXFLAGS) -fobjc-arc $< -framework Foundation -framework CoreGraphics -framework ImageIO -o $@

build/match: quality/Match.mm | build
	$(CXX) $(CXXFLAGS) -fobjc-arc $< -framework Foundation -framework CoreGraphics -framework ImageIO -o $@

build/envelope: quality/Envelope.cpp $(filter-out build/Renderer.o,$(OBJ))
	$(CXX) $(CXXFLAGS) -Isrc $^ -o $@

# 专用分灯测光二进制，正式渲染目标不启用标定入口。
build/expose: $(filter-out build/Renderer.o,$(OBJ)) build/Bench.o
	$(CXX) $^ -framework Foundation -framework CoreGraphics -framework CoreText -framework ImageIO -framework Metal -lz -o $@
build/Bench.o: src/Renderer.mm quality/Bench.hpp | build
	$(CXX) $(CXXFLAGS) -DSEA_LIGHTMETER=1 -fobjc-arc -c $< -o $@
-include build/Bench.d

build/sampling: quality/Sampling.cpp src/Exposure.hpp | build
	$(CXX) $(CXXFLAGS) -Isrc $< -o $@

build/density: quality/Density.mm | build
	$(CXX) $(CXXFLAGS) -fobjc-arc $< -framework Foundation -framework CoreGraphics -framework ImageIO -o $@

# 独立导出声源和相机的相对位置，录混不依赖任何视频像素。
build/acoustic: quality/Acoustic.cpp $(filter-out build/Renderer.o,$(OBJ))
	$(CXX) $(CXXFLAGS) -Isrc $^ -o $@

build/delta: quality/Delta.mm | build
	$(CXX) $(CXXFLAGS) -fobjc-arc $< -framework Foundation -framework CoreGraphics -framework ImageIO -o $@

# 检查程序单独给后肩三角面打标记，正式影片和 GLB 不带诊断色。
LABELS := Geometry Backplate Limbs Details
MARK_FILES := $(patsubst %,build/tags/%.o,$(LABELS))
CHECK_BASE := $(filter-out $(patsubst %,build/%.o,$(LABELS)) build/Renderer.o,$(OBJ))
build/tags/stamp: quality/TagShoulder.py $(patsubst %,src/%.cpp,$(LABELS)) | build
	mkdir -p build/tags
	python3 quality/TagShoulder.py
	touch $@
build/tags/%.cpp: build/tags/stamp
	@test -f "$@"
.PRECIOUS: build/tags/%.cpp
build/tags/%.o: build/tags/%.cpp
	$(CXX) $(CXXFLAGS) -Isrc -c $< -o $@
build/check-shoulder: quality/CheckShoulder.cpp quality/Contact.hpp src/Exposure.hpp $(CHECK_BASE) $(MARK_FILES)
	$(CXX) $(CXXFLAGS) -Isrc $(filter-out %.hpp,$^) -o $@
-include $(MARK_FILES:.o=.d)

.PHONY: check
check: build/verify build/verify-orbit build/envelope build/sampling build/check-shoulder
	build/verify
	build/verify-orbit
	build/envelope
	build/sampling
	build/check-shoulder

# 公共工程以系统的 AVFoundation 完成 4K 合片，不依赖制作机的媒体工具。
build/encode: tools/Encode.mm | build
	$(CXX) $(CXXFLAGS) -fobjc-arc -Wno-deprecated-declarations $< -framework Foundation -framework AVFoundation -framework CoreMedia -framework CoreVideo -framework CoreGraphics -framework ImageIO -o $@
