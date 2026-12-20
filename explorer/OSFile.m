#import "OSFile.h"




@implementation OSFile
@synthesize filename = _filename;
@synthesize path = _path;
@synthesize icon = _icon;
@synthesize isDirectory = _isDirectory;




-(id)initWithFile:(NSString *)file{
	if (!(self = [super init])){
		return nil;
	}

	NSFileManager *fileManager = [NSFileManager defaultManager];


	BOOL isDir;

	if(![fileManager fileExistsAtPath:file isDirectory:&isDir]){
        [self release];
		return nil;
	}

	self.filename = [file lastPathComponent];
	self.path = [file stringByDeletingLastPathComponent];

	UIDocumentInteractionController *documentController = [UIDocumentInteractionController interactionControllerWithURL:[NSURL fileURLWithPath:self.absolutePath]];
	self.icon = [documentController.icons count] ? [documentController.icons objectAtIndex:0] : nil;


	return self;
}



-(NSString *)absolutePath{
	return [NSString stringWithFormat:@"%@/%@", self.path, self.filename];
}





- (void)dealloc {
    [_filename release];
    [_path release];
    [_icon release];
    [super dealloc];
}
@end




