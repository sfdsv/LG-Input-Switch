#import <AppKit/AppKit.h>
#include <Carbon/Carbon.h>
#include <spawn.h>
#include <signal.h>
#include <stdio.h>
extern char **environ;
static int spawnSwitch(char *action) {
    char *args[] = {"./switch", action, NULL};
    pid_t pid;
    return posix_spawn(&pid, args[0], NULL, NULL, args, environ);
}

// One refresh after a burst of display mode / connection notifications.
@interface LGTopology : NSObject
- (void)changed:(NSNotification *)note;
@end
@implementation LGTopology
- (void)refresh { spawnSwitch("refresh"); }
- (void)changed:(NSNotification *)note {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(refresh) object:nil];
    [self performSelector:@selector(refresh) withObject:nil afterDelay:1.0];
}
@end

static OSStatus onKey(EventHandlerCallRef next, EventRef event, void *context) {
    EventHotKeyID key;
    if (GetEventParameter(event,kEventParamDirectObject,typeEventHotKeyID,NULL,sizeof key,NULL,&key)
        || key.signature != 'LGsw' || (key.id != 1 && key.id != 2)) return eventNotHandledErr;
    return spawnSwitch(key.id == 1 ? "mac" : "windows");
}
int main(void) {
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    signal(SIGCHLD,SIG_IGN);
    EventTypeSpec event = {kEventClassKeyboard,kEventHotKeyPressed};
    EventTargetRef target = GetApplicationEventTarget();
    if (InstallEventHandler(target,onKey,1,&event,NULL,NULL)) return 1;
    EventHotKeyRef refs[2];
    for (int i=0;i<2;i++) {
        EventHotKeyID key = {'LGsw',i+1};
        OSStatus status = RegisterEventHotKey(i ? kVK_ANSI_2 : kVK_ANSI_1,controlKey|optionKey,key,target,kEventHotKeyExclusive,&refs[i]);
        if (status) {fprintf(stderr,"Key %d unavailable (%d)\n",i+1,(int)status); return 2;}
    }
    LGTopology *topology = [LGTopology new];
    [[NSNotificationCenter defaultCenter] addObserver:topology selector:@selector(changed:)
         name:NSApplicationDidChangeScreenParametersNotification object:nil];
    [topology changed:nil];
    [NSApp run];
}
