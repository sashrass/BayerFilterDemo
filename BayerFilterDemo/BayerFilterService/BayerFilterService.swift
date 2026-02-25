//
//  BayerFilterService.swift
//  BayerMosaic
//
//  Created by Alexandr Rassokhin on 25.02.2026.
//

import Foundation
import UIKit
import MetalFX

class BayerFilterService {
    
    private let device: any MTLDevice
    private let commandQueue: MTLCommandQueue
    private let bayerGridFuncPipelineState: any MTLComputePipelineState
    private let debayerFuncPipelineState: any MTLComputePipelineState
    
    init() {
        device = MTLCreateSystemDefaultDevice()!
        
        commandQueue = device.makeCommandQueue()!
        
        let funcLibrary = device.makeDefaultLibrary()!
        
        let bayerFilterFunc = funcLibrary.makeFunction(name: "make_bayer_grid")!
        bayerGridFuncPipelineState = try! device.makeComputePipelineState(function: bayerFilterFunc)
        
        let debayerFunc = funcLibrary.makeFunction(name: "debayer")!
        debayerFuncPipelineState = try! device.makeComputePipelineState(function: debayerFunc)
    }
    
    func makeBayerFilterImage(originalImage: CGImage) -> CGImage {
        let imageRGBs = getImageRGBs(image: originalImage)
        
        let bayerGridRGBs = transformImage(funcPipelineState: bayerGridFuncPipelineState,
                                           imageRGBs: imageRGBs,
                                           imageWidth: originalImage.width,
                                           imageHeight: originalImage.height,
                                           transformRegion: MTLRegionMake2D(0, 0, originalImage.width, originalImage.height)
        )
        
        let bayerGridImage = getImageFromRGBs(rgbs: bayerGridRGBs,
                                              width: originalImage.width,
                                              height: originalImage.height
        )
        
        return bayerGridImage
    }
    
    func debayerImage(_ image: CGImage) -> CGImage {
        let imageRGBs = getImageRGBs(image: image)
        
        let debayeredRGBs = transformImage(funcPipelineState: debayerFuncPipelineState,
                                           imageRGBs: imageRGBs,
                                           imageWidth: image.width,
                                           imageHeight: image.height,
                                           transformRegion: MTLRegionMake2D(1, 1, image.width - 2, image.height - 2)
        )
        
        let debayeredImage = getImageFromRGBs(rgbs: debayeredRGBs,
                                              width: image.width,
                                              height: image.height)
        
        return debayeredImage
    }
    
    private func transformImage(funcPipelineState pipelineState: MTLComputePipelineState,
                                imageRGBs: [UInt8],
                                imageWidth: Int,
                                imageHeight: Int,
                                transformRegion: MTLRegion
    ) -> [UInt8] {
        let commandBuffer = commandQueue.makeCommandBuffer()!
        let commandEncoder = commandBuffer.makeComputeCommandEncoder()!
        
        commandEncoder.setComputePipelineState(pipelineState)
        
        let inTextureDesc = MTLTextureDescriptor()
        inTextureDesc.width = imageWidth
        inTextureDesc.height = imageHeight
        
        let outTextureDesc = MTLTextureDescriptor()
        outTextureDesc.width = imageWidth
        outTextureDesc.height = imageHeight
        outTextureDesc.usage = .shaderWrite
        
        let region = MTLRegionMake2D(0, 0, imageWidth, imageHeight)
        let bytesPerRow = 4 * imageWidth
        let rawBytes = imageRGBs.withUnsafeBytes { $0.baseAddress! }
        
        let inTexture = device.makeTexture(descriptor: inTextureDesc)!
        inTexture.replace(region: region,
                          mipmapLevel: 0,
                          withBytes: rawBytes,
                          bytesPerRow: bytesPerRow)
        
        let outTexture = device.makeTexture(descriptor: outTextureDesc)!
        outTexture.replace(region: region,
                           mipmapLevel: 0,
                           withBytes: rawBytes,
                           bytesPerRow: bytesPerRow)
        
        commandEncoder.setTexture(inTexture, index: 0)
        commandEncoder.setTexture(outTexture, index: 1)
        
        let offsetsArr = [transformRegion.origin.x, transformRegion.origin.y].withUnsafeBytes { $0.baseAddress! }
        let offsetsBuffer = device.makeBuffer(bytes: offsetsArr, length: MemoryLayout<Int>.size * 2)
        commandEncoder.setBuffer(offsetsBuffer, offset: 0, index: 0)
        
        commandEncoder.dispatchThreads(MTLSize(width: transformRegion.size.width, height: transformRegion.size.height, depth: 1),
                                       threadsPerThreadgroup: MTLSize(width: pipelineState.maxTotalThreadsPerThreadgroup, height: 1, depth: 1)
        )
        
        commandEncoder.endEncoding()
        
        commandBuffer.commit()
        
        commandBuffer.waitUntilCompleted()
        
        var resArray = Array<UInt8>(repeating: 0, count: imageRGBs.count)
        
        outTexture.getBytes(&resArray,
                            bytesPerRow: bytesPerRow,
                            from: MTLRegionMake2D(0, 0, imageWidth, imageHeight),
                            mipmapLevel: 0)
        
        return resArray
    }
}

private extension BayerFilterService {
    private func getImageRGBs(image: CGImage) -> [UInt8] {
        let width = image.width
        let height = image.height
        
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * width
        
        var pixelData = [UInt8](repeating: 0, count: height * bytesPerRow)
        
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let context = CGContext(
            data: &pixelData,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        
        context?.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        
        return pixelData
    }
    
    private func getImageFromRGBs(rgbs: [UInt8], width: Int, height: Int) -> CGImage {
        let numBytes = rgbs.count
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let data = CFDataCreate(nil, rgbs, numBytes)
        let provider = CGDataProvider(data: data!)!
        
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * width
        
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: bytesPerPixel * 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: CGColorRenderingIntent.defaultIntent)!
    }
}
