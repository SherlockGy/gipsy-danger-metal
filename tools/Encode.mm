#import <AVFoundation/AVFoundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <stdexcept>
#include <thread>

namespace {
constexpr int width=3840, height=2160, fps=24, frameCount=1344;
const char *prefix="[encode 出击合片][fps=24]";

void require(bool ok, const char *message, NSError *error=nil) {
    if (!ok) throw std::runtime_error(std::string(message)+(error?" "+std::string(error.localizedDescription.UTF8String):""));
}

// 图像已经过成片调色。沿用 PNG 的显示色值，避免在系统显示器配置下再次映射。
bool draw(NSURL *url, CVPixelBufferRef buffer) {
    auto source=CGImageSourceCreateWithURL((__bridge CFURLRef)url,nullptr);
    if (!source) return false;
    auto image=CGImageSourceCreateImageAtIndex(source,0,nullptr);
    CFRelease(source);
    if (!image) return false;
    bool valid=CGImageGetWidth(image)==width && CGImageGetHeight(image)==height && CGImageGetBitsPerComponent(image)==16;
    if (valid && CVPixelBufferLockBaseAddress(buffer,0)==kCVReturnSuccess) {
        auto cs=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        auto context=CGBitmapContextCreate(CVPixelBufferGetBaseAddress(buffer),width,height,8,
            CVPixelBufferGetBytesPerRow(buffer),cs,uint32_t(kCGBitmapByteOrder32Little)|uint32_t(kCGImageAlphaNoneSkipFirst));
        auto pixels=CGImageCreateCopyWithColorSpace(image,cs);
        valid=context && pixels;
        if (valid) CGContextDrawImage(context,CGRectMake(0,0,width,height),pixels);
        if (pixels) CGImageRelease(pixels);
        if (context) CGContextRelease(context);
        CGColorSpaceRelease(cs);
        CVPixelBufferUnlockBaseAddress(buffer,0);
    } else valid=false;
    CGImageRelease(image);
    return valid;
}

void encode(NSURL *folder, NSURL *mix, NSURL *target) {
    require(![NSFileManager.defaultManager fileExistsAtPath:target.path],"输出已存在");
    const CMTime end=CMTimeMake(frameCount,fps);
    AVURLAsset *sound=[AVURLAsset URLAssetWithURL:mix options:nil];
    AVAssetTrack *track=[sound tracksWithMediaType:AVMediaTypeAudio].firstObject;
    require(track && CMTimeCompare(sound.duration,end)==0,"终混时长与帧序列不符");
    NSError *error=nil;
    AVAssetReader *reader=[[AVAssetReader alloc] initWithAsset:sound error:&error];
    require(reader!=nil,"终混无法读取",error);
    NSDictionary *pcm=@{AVFormatIDKey:@(kAudioFormatLinearPCM),AVLinearPCMBitDepthKey:@24,
        AVLinearPCMIsFloatKey:@NO,AVLinearPCMIsBigEndianKey:@NO,AVLinearPCMIsNonInterleaved:@NO};
    AVAssetReaderTrackOutput *audio=[AVAssetReaderTrackOutput assetReaderTrackOutputWithTrack:track outputSettings:pcm];
    require([reader canAddOutput:audio],"终混解码器不可用");
    [reader addOutput:audio];

    AVAssetWriter *writer=[AVAssetWriter assetWriterWithURL:target fileType:AVFileTypeMPEG4 error:&error];
    require(writer!=nil,"无法创建 MP4",error);
    writer.shouldOptimizeForNetworkUse=YES;
    NSDictionary *color=@{AVVideoColorPrimariesKey:AVVideoColorPrimaries_ITU_R_709_2,
        AVVideoTransferFunctionKey:AVVideoTransferFunction_ITU_R_709_2,
        AVVideoYCbCrMatrixKey:AVVideoYCbCrMatrix_ITU_R_709_2};
    NSDictionary *compression=@{AVVideoAverageBitRateKey:@108000000, AVVideoMaxKeyFrameIntervalKey:@(fps),
        AVVideoExpectedSourceFrameRateKey:@(fps), AVVideoProfileLevelKey:AVVideoProfileLevelH264HighAutoLevel};
    NSDictionary *video=@{AVVideoCodecKey:AVVideoCodecTypeH264, AVVideoWidthKey:@(width),
        AVVideoHeightKey:@(height),AVVideoColorPropertiesKey:color,AVVideoCompressionPropertiesKey:compression};
    AVAssetWriterInput *picture=[AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:video];
    NSDictionary *attributes=@{(id)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_32BGRA),
        (id)kCVPixelBufferWidthKey:@(width),(id)kCVPixelBufferHeightKey:@(height),
        (id)kCVPixelBufferCGBitmapContextCompatibilityKey:@YES,(id)kCVPixelBufferIOSurfacePropertiesKey:@{}};
    auto pipe=[AVAssetWriterInputPixelBufferAdaptor assetWriterInputPixelBufferAdaptorWithAssetWriterInput:picture
                                                                             sourcePixelBufferAttributes:attributes];
    NSDictionary *aac=@{AVFormatIDKey:@(kAudioFormatMPEG4AAC), AVNumberOfChannelsKey:@2,
        AVSampleRateKey:@48000, AVEncoderBitRateKey:@320000};
    auto music=[AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeAudio outputSettings:aac];
    require([writer canAddInput:picture],"设备不支持此 4K 编码设置");
    [writer addInput:picture];
    require([writer canAddInput:music],"无法创建 AAC 音轨");
    [writer addInput:music];
    require([reader startReading],"无法开始读音频",reader.error);
    require([writer startWriting],"无法开始写入",writer.error);
    [writer startSessionAtSourceTime:kCMTimeZero];

    // 使用两个输入各自的就绪状态交错写入，避免音频或图像排队导致互相等待。
    int index=0;
    long samples=0;
    bool done=false;
    auto last=std::chrono::steady_clock::now();
    while (!done || index<frameCount) @autoreleasepool {
        require(writer.status==AVAssetWriterStatusWriting,"写入中断",writer.error);
        bool progress=false;
        if (!done && music.readyForMoreMediaData) {
            CMSampleBufferRef sample=[audio copyNextSampleBuffer];
            if (sample) {
                samples+=CMSampleBufferGetNumSamples(sample);
                bool ok=[music appendSampleBuffer:sample];
                CFRelease(sample);
                require(ok,"音频写入失败",writer.error);
            } else {
                require(reader.status==AVAssetReaderStatusCompleted && samples==frameCount*48000L/fps,
                        "音频采样数与帧长不符",reader.error);
                [music markAsFinished];
                done=true;
            }
            progress=true;
        }
        if (index<frameCount && picture.readyForMoreMediaData) {
            CVPixelBufferRef buffer=nullptr;
            require(pipe.pixelBufferPool && CVPixelBufferPoolCreatePixelBuffer(nullptr,pipe.pixelBufferPool,&buffer)==kCVReturnSuccess,
                    "像素缓冲申请失败");
            NSURL *url=[folder URLByAppendingPathComponent:[NSString stringWithFormat:@"%05d.png",index]];
            bool loaded=draw(url,buffer);
            bool added=loaded && [pipe appendPixelBuffer:buffer withPresentationTime:CMTimeMake(index,fps)];
            CVPixelBufferRelease(buffer);
            require(loaded,("帧损坏或格式不符 "+std::to_string(index)).c_str());
            require(added,"画面写入失败",writer.error);
            if (++index==frameCount) [picture markAsFinished];
            if (index%fps==0) fprintf(stderr,"%s 完成 %d / %d 帧\n",prefix,index,frameCount);
            progress=true;
        }
        if (progress) last=std::chrono::steady_clock::now();
        else {
            require(std::chrono::steady_clock::now()-last<std::chrono::seconds(90),"编码器持续未响应");
            std::this_thread::sleep_for(std::chrono::milliseconds(3));
        }
    }
    [writer endSessionAtSourceTime:end];
    dispatch_semaphore_t completed=dispatch_semaphore_create(0);
    [writer finishWritingWithCompletionHandler:^{ dispatch_semaphore_signal(completed); }];
    require(dispatch_semaphore_wait(completed, dispatch_time(DISPATCH_TIME_NOW,120*NSEC_PER_SEC))==0,"等待 MP4 收尾超时");
    require(writer.status==AVAssetWriterStatusCompleted,"封装失败",writer.error);
    AVURLAsset *result=[AVURLAsset URLAssetWithURL:target options:nil];
    AVAssetTrack *v=[result tracksWithMediaType:AVMediaTypeVideo].firstObject;
    AVAssetTrack *a=[result tracksWithMediaType:AVMediaTypeAudio].firstObject;
    require(v && a && v.naturalSize.width==width && v.naturalSize.height==height &&
        std::abs(v.nominalFrameRate-fps)<.001 && CMTimeCompare(v.timeRange.duration,end)==0 &&
        std::abs(CMTimeGetSeconds(a.timeRange.duration)-CMTimeGetSeconds(end))<.001,"合片回读不通过");
    fprintf(stderr,"%s 已通过音画轨道与时长检查\n",prefix);
}
}

int main(int argc, char **argv) {
    @autoreleasepool {
        try {
            require(argc==4,"用法：4K 帧目录 终混.wav 输出.mp4");
            auto file=[](const char *path){return [NSURL fileURLWithPath:[NSString stringWithUTF8String:path]];};
            encode(file(argv[1]),file(argv[2]),file(argv[3]));
        } catch(const std::exception& e) {
            fprintf(stderr,"%s %s\n",prefix,e.what());
            return 1;
        }
    }
}
