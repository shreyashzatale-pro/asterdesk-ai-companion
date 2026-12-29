#include "PowerBridge.h"
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/ps/IOPowerSources.h>
/* The Copy snapshot is owned; the Get source is borrowed. Unknown fails to battery. */
int aster_on_ac_power(void) {
    CFTypeRef snapshot=IOPSCopyPowerSourcesInfo();
    if (!snapshot) return 0;
    CFStringRef source=IOPSGetProvidingPowerSourceType(snapshot);
    int connected=source && CFEqual(source,CFSTR("AC Power"));
    CFRelease(snapshot);
    return connected;
}
