// Flight for iPad: lets you pick songs from the Files app. The game cannot open that window by itself, so this small piece does it.
// The game writes Documents/songs/.pick, this opens the window, copies what you picked into Documents/songs and answers with the number in .got.
// Kinds the game cannot play (M4A, AAC, AIFF, FLAC) are turned into WAV here. Nothing leaves the iPad.
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface FlightSongPicker : NSObject <UIDocumentPickerDelegate>
@end
static FlightSongPicker *only = nil;

@implementation FlightSongPicker
+ (void)load {
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
		only = [FlightSongPicker new];
		[NSTimer scheduledTimerWithTimeInterval:0.4 target:only selector:@selector(look) userInfo:nil repeats:YES];
	});
}
- (NSString *)songs { return [[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject] stringByAppendingPathComponent:@"songs"]; }
- (void)look {
	NSString *ask = [[self songs] stringByAppendingPathComponent:@".pick"];
	if (![[NSFileManager defaultManager] fileExistsAtPath:ask]) return;
	UIWindow *win = nil;
	for (UIScene *s in UIApplication.sharedApplication.connectedScenes) if ([s isKindOfClass:[UIWindowScene class]]) for (UIWindow *w in ((UIWindowScene *)s).windows) if (!win || w.isKeyWindow) win = w;
	if (!win) for (UIWindow *w in [UIApplication.sharedApplication valueForKey:@"windows"]) if (!win || w.isKeyWindow) win = w;
	UIViewController *on = win.rootViewController; while (on.presentedViewController) on = on.presentedViewController;
	if (!on) return;
	[[NSFileManager defaultManager] removeItemAtPath:ask error:nil];
	UIDocumentPickerViewController *p = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeAudio] asCopy:YES];
	p.allowsMultipleSelection = YES; p.delegate = self; p.modalPresentationStyle = UIModalPresentationFormSheet; [on presentViewController:p animated:YES completion:nil];
}
- (void)answer:(NSInteger)n { [[NSString stringWithFormat:@"%ld", (long)n] writeToFile:[[self songs] stringByAppendingPathComponent:@".got"] atomically:YES encoding:NSUTF8StringEncoding error:nil]; }
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)c { [self answer:0]; }
- (void)documentPicker:(UIDocumentPickerViewController *)c didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSFileManager *fm = [NSFileManager defaultManager];
		for (NSURL *u in urls) {
			BOOL held = [u startAccessingSecurityScopedResource]; NSString *ext = u.pathExtension.lowercaseString, *name = [u.lastPathComponent stringByDeletingPathExtension];
			if ([@[@"mp3", @"ogg", @"wav"] containsObject:ext]) {
				NSString *to = [[self songs] stringByAppendingPathComponent:[NSString stringWithFormat:@"%@.%@", name, ext]]; [fm removeItemAtPath:to error:nil]; [fm copyItemAtPath:u.path toPath:to error:nil];
			} else [self wav:u name:name];
			if (held) [u stopAccessingSecurityScopedResource];
		}
		dispatch_async(dispatch_get_main_queue(), ^{ [self answer:(NSInteger)urls.count]; });
	});
}
- (void)wav:(NSURL *)u name:(NSString *)name {
	NSError *e = nil; AVAudioFile *in = [[AVAudioFile alloc] initForReading:u error:&e]; if (!in) return;
	double rate = MIN(in.processingFormat.sampleRate, 44100.0); AVAudioChannelCount ch = MIN(in.processingFormat.channelCount, 2);
	NSString *to = [[self songs] stringByAppendingPathComponent:[name stringByAppendingString:@".wav"]], *tmp = [NSTemporaryDirectory() stringByAppendingPathComponent:@"flight-song.wav"]; NSFileManager *fm = [NSFileManager defaultManager]; [fm removeItemAtPath:tmp error:nil];
	@autoreleasepool {
		AVAudioFile *out = [[AVAudioFile alloc] initForWriting:[NSURL fileURLWithPath:tmp] settings:@{ AVFormatIDKey: @(kAudioFormatLinearPCM), AVSampleRateKey: @(rate), AVNumberOfChannelsKey: @(ch), AVLinearPCMBitDepthKey: @16, AVLinearPCMIsFloatKey: @NO, AVLinearPCMIsBigEndianKey: @NO } error:&e]; if (!out) return;
		AVAudioConverter *cv = [[AVAudioConverter alloc] initFromFormat:in.processingFormat toFormat:out.processingFormat]; if (!cv) return;
		__block BOOL end = NO;
		while (YES) {
			AVAudioPCMBuffer *o = [[AVAudioPCMBuffer alloc] initWithPCMFormat:out.processingFormat frameCapacity:16384];
			AVAudioConverterOutputStatus st = [cv convertToBuffer:o error:&e withInputFromBlock:^AVAudioBuffer *(AVAudioPacketCount n, AVAudioConverterInputStatus *s) {
				if (end) { *s = AVAudioConverterInputStatus_EndOfStream; return nil; }
				AVAudioPCMBuffer *b = [[AVAudioPCMBuffer alloc] initWithPCMFormat:in.processingFormat frameCapacity:n]; NSError *x = nil;
				if (![in readIntoBuffer:b error:&x] || b.frameLength == 0) { end = YES; *s = AVAudioConverterInputStatus_EndOfStream; return nil; }
				*s = AVAudioConverterInputStatus_HaveData; return b;
			}];
			if (o.frameLength > 0 && ![out writeFromBuffer:o error:&e]) break;
			if (st != AVAudioConverterOutputStatus_HaveData) break;
		}
	}
	[fm removeItemAtPath:to error:nil]; [fm moveItemAtPath:tmp toPath:to error:nil];
}
@end
