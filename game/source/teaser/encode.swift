// A list of pictures from standard input and a wav become one mp4: encode <out.mp4> <sound.wav> <width> <height> <fps> <bits per second>
import AVFoundation
import ImageIO
let a = CommandLine.arguments
let out = URL(fileURLWithPath: a[1]), sound = AVURLAsset(url: URL(fileURLWithPath: a[2]))
let w = Int(a[3])!, h = Int(a[4])!, fps = Int32(a[5])!, bits = Int(a[6])!
try? FileManager.default.removeItem(at: out)
let writer = try AVAssetWriter(outputURL: out, fileType: .mp4)
writer.shouldOptimizeForNetworkUse = true
let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h,
    AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: bits, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel, AVVideoMaxKeyFrameIntervalKey: 120]])
let frames = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h])
let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 192_000])
for one in [video, audio] { one.expectsMediaDataInRealTime = false; writer.add(one) }
let reader = try AVAssetReader(asset: sound)
let track = AVAssetReaderTrackOutput(track: sound.tracks(withMediaType: .audio)[0], outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false])
reader.add(track); reader.startReading()
writer.startWriting(); writer.startSession(atSourceTime: .zero)
let both = DispatchGroup()
both.enter()
audio.requestMediaDataWhenReady(on: DispatchQueue(label: "sound")) {
    while audio.isReadyForMoreMediaData {
        guard let piece = track.copyNextSampleBuffer() else { audio.markAsFinished(); both.leave(); return }
        audio.append(piece)
    }
}
var n: Int64 = 0
let space = CGColorSpace(name: CGColorSpace.sRGB)!
while let path = readLine() {
    autoreleasepool {
        while !video.isReadyForMoreMediaData { usleep(2000) }
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil), let picture = CGImageSourceCreateImageAtIndex(source, 0, nil) else { print("cannot read \(path)"); exit(1) }
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, frames.pixelBufferPool!, &buffer)
        CVPixelBufferLockBaseAddress(buffer!, [])
        let page = CGContext(data: CVPixelBufferGetBaseAddress(buffer!), width: w, height: h, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer!), space: space, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        page.interpolationQuality = .high
        // The numbers are kept as they are: the recording is already meant for a screen.
        page.draw(picture.copy(colorSpace: space) ?? picture, in: CGRect(x: 0, y: 0, width: w, height: h))
        CVPixelBufferUnlockBaseAddress(buffer!, [])
        frames.append(buffer!, withPresentationTime: CMTime(value: n, timescale: fps))
    }
    n += 1
}
video.markAsFinished(); both.wait()
let end = DispatchSemaphore(value: 0)
writer.finishWriting { end.signal() }
end.wait()
print(writer.status == .completed ? "OK \(n) frames" : "FAILED \(String(describing: writer.error))")
exit(writer.status == .completed ? 0 : 1)
