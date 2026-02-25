//
//  linear_interpolation.metal
//  BayerMosaic
//
//  Created by Alexandr Rassokhin on 25.02.2026.
//

#include <metal_stdlib>
using namespace metal;

kernel void make_bayer_grid(texture2d<float, access::read> inTexture [[texture(0)]],
                            texture2d<float, access::write> outTexture [[texture(1)]],
                            uint2 index [[thread_position_in_grid]]) {
    auto rgba = inTexture.read(index);
    
    bool isEvenRow = index[1] % 2 == 0;
    bool isEvenCol = index[0] % 2 == 0;
    
    if (isEvenRow && isEvenCol) { // G
        rgba[0] = 0;
        rgba[2] = 0;
    } else if (isEvenRow && !isEvenCol) { // R
        rgba[1] = 0;
        rgba[2] = 0;
    } else if (!isEvenRow && isEvenCol) { // B
        rgba[0] = 0;
        rgba[1] = 0;
    } else { // G
        rgba[0] = 0;
        rgba[2] = 0;
    }
    
    outTexture.write(rgba, index);
}

kernel void debayer(texture2d<float, access::read> inTexture [[texture(0)]],
                    texture2d<float, access::write> outTexture [[texture(1)]],
                    constant uint2 *_indexOffset [[buffer(0)]],
                    uint2 regionIndex [[thread_position_in_grid]]) {
    
    uint2 indexOffset = _indexOffset[0];
    uint2 pixelIndex = { regionIndex[0] + indexOffset[0], regionIndex[1] + indexOffset[1] };
    
    bool isEvenRow = pixelIndex[1] % 2 == 0;
    bool isEvenCol = pixelIndex[0] % 2 == 0;
    
    uint x = pixelIndex[0];
    uint y = pixelIndex[1];
    
    auto topRGB = inTexture.read(uint2{x, y - 1});
    auto bottomRGB = inTexture.read(uint2{x, y + 1});
    auto leftRGB = inTexture.read(uint2{x - 1, y});
    auto rightRGB = inTexture.read(uint2{x + 1, y});

    auto topLeftRGB = inTexture.read(uint2{x - 1, y - 1});
    auto bottomLeftRGB = inTexture.read(uint2{x - 1, y + 1});
    auto topRightRGB = inTexture.read(uint2{x + 1, y - 1});
    auto bottomRightRGB = inTexture.read(uint2{x + 1, y + 1});
    
    auto rgba = inTexture.read(pixelIndex);
    
    if (isEvenRow && isEvenCol) { // G
        rgba[0] = (leftRGB[0] + rightRGB[0]) / 2;
        rgba[2] = (topRGB[2] + bottomRGB[2]) / 2;

    } else if (isEvenRow && !isEvenCol) { // R
        rgba[1] = (topRGB[1] + bottomRGB[1] +
                   leftRGB[1] + rightRGB[1]) / 4;
        
        rgba[2] = (topLeftRGB[2] + topRightRGB[2] +
                   bottomLeftRGB[2] + bottomRightRGB[2]) / 4;
        
    } else if (!isEvenRow && isEvenCol) { // B
        rgba[0] = (topLeftRGB[0] + topRightRGB[0] +
                   bottomLeftRGB[0] + bottomRightRGB[0]) / 4;

        rgba[1] = (topRGB[1] + bottomRGB[1] +
                   leftRGB[1] + rightRGB[1]) / 4;
    } else { // G
        rgba[0] = (topRGB[0] + bottomRGB[0]) / 2;
        rgba[2] = (leftRGB[2] + rightRGB[2]) / 2;
    }
    
    outTexture.write(rgba, pixelIndex);
}
