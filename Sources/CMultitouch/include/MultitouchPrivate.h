#ifndef MULTITOUCH_PRIVATE_H
#define MULTITOUCH_PRIVATE_H

#include <stdint.h>
#include <stdbool.h>
#include <CoreFoundation/CoreFoundation.h>

typedef void *MTDeviceRef;

typedef struct {
    float x;
    float y;
} MTPoint;

typedef struct {
    MTPoint position;
    MTPoint velocity;
} MTVector;

/// Exact 64-bit macOS MultitouchSupport touch structure (96 bytes).
/// States:
///   0 = notTouching, 1 = notTracking, 2 = startInRange, 3 = hoverInRange,
///   4 = makeTouch, 5 = touching, 6 = breakTouch, 7 = lingerInRange, 8 = outOfRange
typedef struct {
    int32_t frame;
    double timestamp;
    int32_t identifier;
    int32_t state;
    int32_t fingerID;
    int32_t handID;
    MTVector normalized;
    float size;
    int32_t zero1;
    float angle;
    float majorAxis;
    float minorAxis;
    MTVector absolute;
    int32_t zero2;
    int32_t zero3;
    float density;
} MTTouch;

typedef int (*MTContactCallbackFunction)(
    MTDeviceRef device,
    MTTouch *touches,
    int32_t numTouches,
    double timestamp,
    int32_t frame
);

_Static_assert(sizeof(MTTouch) == 96, "MTTouch struct size must be 96 bytes on 64-bit macOS");

#endif /* MULTITOUCH_PRIVATE_H */
