// Front depth includes translucent terrain. Back depth is solid terrain only.
#if defined VOXY
    uniform sampler2D vxDepthTexTrans;
    uniform sampler2D vxDepthTexOpaque;
    #define dhVoxyDepthTex vxDepthTexTrans
    #define dhVoxyDepthTex1 vxDepthTexOpaque
#elif defined DISTANT_HORIZONS
    uniform sampler2D dhDepthTex;
    uniform sampler2D dhDepthTex1;
    #define dhVoxyDepthTex dhDepthTex
    #define dhVoxyDepthTex1 dhDepthTex1
#endif
#if defined VOXY || defined DISTANT_HORIZONS
    float eclipseReadLod(sampler2D layer, ivec2 pixel) {
        // A scaled LOD viewport may end one pixel before the last native sample.
        if (any(greaterThanEqual(uvec2(pixel),uvec2(textureSize(layer,0))))) return 1.0;
        float z = texelFetch(layer,pixel,0).r;
        // Some drivers report a missing depth attachment as zero at startup.
        return z > 0.0 && z < 1.0 ? z : 1.0;
    }
#endif
