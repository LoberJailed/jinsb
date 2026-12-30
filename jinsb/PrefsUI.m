//  PrefsUI.m - the "Tweaks" tab: every tweak compiled into the app with its switch, and a page of settings for the
//  tweaks that have some (Prefs.m).
#import "Prefs.h"
#import "Bridge.h"
#import "Sources.h"
#import "Script.h"
#import "ProfileDeb.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

// ---------------- one tweak's settings ----------------
@interface TweakPrefsViewController () <UITextFieldDelegate>
@property (nonatomic, copy) NSString *tweak;
@end

@implementation TweakPrefsViewController { NSArray<NSDictionary *> *_rows; }
- (instancetype)initWithTweak:(NSString *)tweak {
    if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) { _tweak = [tweak copy]; _rows = prefs_schema(tweak) ?: @[]; self.title = tweak; }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:T(@"Defaults") style:UIBarButtonItemStylePlain target:self action:@selector(defaults)];
}
- (void)defaults { [self.view endEditing:YES]; prefs_reset(_tweak); [self.tableView reloadData]; }
- (NSArray<NSDictionary *> *)settings { return [_rows filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSDictionary *r, id b) { return [r[@"kind"] integerValue] != PrefNote; }]]; }
- (NSString *)notes { NSMutableArray *a = [NSMutableArray array]; for (NSDictionary *r in _rows) if ([r[@"kind"] integerValue] == PrefNote) [a addObject:T(r[@"title"])]; return [a componentsJoinedByString:@"\n"]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 1; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return [self settings].count; }
- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s { return [self notes]; }
static NSString *number_text(double v, double step) { return step >= 1 ? [NSString stringWithFormat:@"%.0f", v] : [NSString stringWithFormat:@"%.1f", v]; }
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    NSDictionary *r = [self settings][ip.row]; NSString *key = r[@"key"]; PrefKind kind = [r[@"kind"] integerValue]; id value = prefs_get(_tweak, key);
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone; cell.textLabel.text = T(r[@"title"]); cell.textLabel.numberOfLines = 0;
    __weak typeof(self) me = self; NSString *tweak = _tweak;
    if (kind == PrefSwitch) {
        UISwitch *sw = [UISwitch new]; sw.on = [value boolValue];
        [sw addAction:[UIAction actionWithHandler:^(UIAction *a) { prefs_set(tweak, key, @(((UISwitch *)a.sender).on)); }] forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
    } else if (kind == PrefSlider) {
        // title and value on the first line, the slider under them
        double lo = [r[@"min"] doubleValue], hi = [r[@"max"] doubleValue], step = [r[@"step"] doubleValue] ?: 1;
        cell.textLabel.text = nil;
        UILabel *title = [UILabel new], *shown = [UILabel new]; UISlider *slider = [UISlider new];
        title.text = T(r[@"title"]); title.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody]; title.numberOfLines = 0;
        shown.text = number_text([value doubleValue], step); shown.textColor = UIColor.secondaryLabelColor; shown.font = [UIFont monospacedDigitSystemFontOfSize:17 weight:UIFontWeightRegular];
        [shown setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        slider.minimumValue = lo; slider.maximumValue = hi; slider.value = [value doubleValue];
        [slider addAction:[UIAction actionWithHandler:^(UIAction *a) { UISlider *s = a.sender; double v = round(s.value / step) * step; v = MIN(hi, MAX(lo, v));
            if (fabs(v - [prefs_get(tweak, key) doubleValue]) < 1e-6) return;
            shown.text = number_text(v, step); prefs_set(tweak, key, @(v)); }] forControlEvents:UIControlEventValueChanged];
        [slider addAction:[UIAction actionWithHandler:^(UIAction *a) { UISlider *s = a.sender; [s setValue:[prefs_get(tweak, key) doubleValue] animated:YES]; }] forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside];
        UIStackView *top = [[UIStackView alloc] initWithArrangedSubviews:@[title, shown]]; top.spacing = 8;
        UIStackView *all = [[UIStackView alloc] initWithArrangedSubviews:@[top, slider]]; all.axis = UILayoutConstraintAxisVertical; all.spacing = 6; all.translatesAutoresizingMaskIntoConstraints = NO;
        [cell.contentView addSubview:all]; UILayoutGuide *g = cell.contentView.layoutMarginsGuide;
        [NSLayoutConstraint activateConstraints:@[[all.topAnchor constraintEqualToAnchor:g.topAnchor constant:2], [all.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-2],
            [all.leadingAnchor constraintEqualToAnchor:g.leadingAnchor], [all.trailingAnchor constraintEqualToAnchor:g.trailingAnchor]]];
    } else if (kind == PrefText) {
        UITextField *field = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 190, 34)]; field.text = [value description]; field.placeholder = [r[@"default"] description];
        field.textAlignment = NSTextAlignmentRight; field.autocorrectionType = UITextAutocorrectionTypeNo; field.autocapitalizationType = UITextAutocapitalizationTypeNone; field.spellCheckingType = UITextSpellCheckingTypeNo;
        field.returnKeyType = UIReturnKeyDone; field.clearButtonMode = UITextFieldViewModeWhileEditing; field.delegate = self; field.textColor = UIColor.secondaryLabelColor;
        [field addAction:[UIAction actionWithHandler:^(UIAction *a) { UITextField *f = a.sender; prefs_set(tweak, key, f.text.length ? f.text : nil); if (!f.text.length) f.text = [prefs_get(tweak, key) description]; }] forControlEvents:UIControlEventEditingDidEnd];
        cell.accessoryView = field;
    } else if (kind == PrefChoice) {
        // a pop-up button: the options as a menu, the chosen one as its title
        NSMutableArray *items = [NSMutableArray array]; NSString *now = [value description];
        UIButtonConfiguration *conf = [UIButtonConfiguration plainButtonConfiguration]; conf.contentInsets = NSDirectionalEdgeInsetsMake(6, 6, 6, 0);
        UIButton *button = [UIButton buttonWithConfiguration:conf primaryAction:nil];
        for (NSString *option in r[@"options"]) { UIAction *a = [UIAction actionWithTitle:T(option) image:nil identifier:nil handler:^(UIAction *act) { prefs_set(tweak, key, option); [me.tableView reloadData]; }];
            a.state = [option isEqualToString:now] ? UIMenuElementStateOn : UIMenuElementStateOff; [items addObject:a]; }
        button.menu = [UIMenu menuWithChildren:items]; button.showsMenuAsPrimaryAction = YES; button.changesSelectionAsPrimaryAction = YES;
        [button sizeToFit]; CGRect f = button.frame; f.size.width = MIN(MAX(f.size.width, 60), 220); f.size.height = 36; button.frame = f;
        cell.accessoryView = button;
    }
    return cell;
}
- (BOOL)textFieldShouldReturn:(UITextField *)field { [field resignFirstResponder]; return YES; }
@end

// ---------------- the list of tweaks ----------------
@interface TweaksViewController () <UIDocumentPickerDelegate>
@end
@implementation TweaksViewController {
    NSArray<NSString *> *_names;
    NSArray<NSDictionary *> *_installed, *_profiles;
}
- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }
- (void)viewDidLoad {
    [super viewDidLoad]; self.title = T(@"Tweaks");
    NSMutableArray *a = [NSMutableArray array]; for (NSString *n in rl_tweak_names()) if (![n isEqualToString:@"selftest"] && rl_tweak_fits(n)) [a addObject:n]; _names = a;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(reload) name:SourcesChanged object:nil];
}
- (void)reload {
    NSMutableArray *a = [NSMutableArray array]; for (NSDictionary *p in sources_installed()) if (rl_device_fits(p[@"only"])) [a addObject:p];
    _installed = a;
    NSMutableArray *profiles = [NSMutableArray array];
    for (NSString *name in _names) {
        NSDictionary *profile = prefs_profile(name);
        if (profile) [profiles addObject:profile];
    }
    _profiles = profiles;
    [self.tableView reloadData];
}
- (void)pickProfile {
    UTType *deb = [UTType typeWithFilenameExtension:@"deb" conformingToType:UTTypeData];
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[deb ?: UTTypeData] asCopy:NO];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}
- (void)message:(NSString *)text {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:T(@"Settings profile") message:text preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:T(@"OK") style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url = urls.firstObject;
    if (!url) return;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BOOL scoped = [url startAccessingSecurityScopedResource];
        __block NSData *data = nil;
        if ([url.pathExtension.lowercaseString isEqualToString:@"deb"]) {
            NSFileCoordinator *coordinator = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
            [coordinator coordinateReadingItemAtURL:url options:0 error:NULL byAccessor:^(NSURL *file) {
                NSFileHandle *handle = [NSFileHandle fileHandleForReadingFromURL:file error:NULL];
                if (!handle) return;
                NSMutableData *buffer = [NSMutableData data];
                NSError *error = nil;
                while (buffer.length < 65537) {
                    NSData *chunk = [handle readDataUpToLength:65537-buffer.length error:&error];
                    if (!chunk.length || error) break;
                    [buffer appendData:chunk];
                }
                [handle closeAndReturnError:NULL];
                if (!error) data = buffer;
            }];
        }
        if (scoped) [url stopAccessingSecurityScopedResource];
        ProfileBytes json = NULL;
        size_t length = profile_json(data.bytes, data.length, &json);
        NSDictionary *profile = length ? [NSJSONSerialization JSONObjectWithData:[NSData dataWithBytes:json length:length] options:0 error:NULL] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!data) { [self message:T(@"Could not read the .deb file.")]; return; }
            if (!prefs_valid_profile(profile) || ![self->_names containsObject:profile[@"tweak"]]) {
                [self message:T(@"Choose a jinsb settings profile for a built-in tweak on this device. Native tweaks, scripts and compressed packages are unsupported.")]; return;
            }
            [self confirmProfile:profile];
        });
    });
}
- (void)confirmProfile:(NSDictionary *)profile {
    NSString *name = profile[@"tweak"];
    BOOL replace = prefs_profile(name) != nil;
    NSMutableString *details = [NSMutableString stringWithFormat:@"%@ · %@\n", name, profile[@"name"]];
    for (NSDictionary *r in prefs_schema(name)) {
        id value = profile[@"values"][r[@"key"]];
        if (value) [details appendFormat:@"\n%@: %@", T(r[@"title"]), value];
    }
    if (replace) [details appendFormat:@"\n\n%@", T(@"This will remove the previous profile for this tweak.")];
    [details appendFormat:@"\n\n%@", T(@"The new profile starts off.")];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:T(@"Import settings profile?") message:details preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:T(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:replace ? T(@"Replace") : T(@"Import") style:replace ? UIAlertActionStyleDestructive : UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        prefs_save_profile(name, profile);
        [self reload];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (NSInteger)profileSection { return _installed.count ? 2 : 1; }
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; [self reload]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return self.profileSection + 1; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return s == self.profileSection ? _profiles.count+1 : s ? _installed.count : _names.count; }
- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s { return s == self.profileSection ? T(@"Settings profiles") : s ? T(@"From sources") : T(@"Built in"); }
- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s {
    if (s == self.profileSection) return T(@"Enable the built-in tweak separately. Turn off its profile to restore your settings. Swipe to remove.");
    return s ? T(@"A tweak from a source starts and stops with its switch. Swipe a row to remove it.")
             : T(@"A switch chooses what the next Inject starts; a tweak that is already running stays until this app ends. Settings apply at once.");
}
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    if (ip.section == self.profileSection) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
        if (!ip.row) {
            cell.textLabel.text = T(@"Import .deb profile");
            cell.textLabel.textColor = self.view.tintColor;
            cell.imageView.image = [UIImage systemImageNamed:@"square.and.arrow.down"];
        } else {
            NSDictionary *profile = _profiles[ip.row-1];
            cell.textLabel.text = profile[@"name"];
            cell.detailTextLabel.text = profile[@"tweak"];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            UISwitch *sw = [UISwitch new];
            sw.on = [profile[@"enabled"] boolValue];
            __weak typeof(self) weakSelf = self;
            [sw addAction:[UIAction actionWithHandler:^(UIAction *action) {
                NSMutableDictionary *updated = [profile mutableCopy];
                updated[@"enabled"] = @(((UISwitch *)action.sender).on);
                prefs_save_profile(profile[@"tweak"], updated);
                [weakSelf reload];
            }] forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
        }
        return cell;
    }
    NSDictionary *package = ip.section ? _installed[ip.row] : nil; NSString *name = package ? package[@"id"] : _names[ip.row]; BOOL settings = prefs_schema(name).count > 0;
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.textLabel.text = package ? (package[@"name"] ?: name) : name;
    cell.detailTextLabel.text = package ? [NSString stringWithFormat:@"%@%@", package[@"version"] ?: @"", settings ? [@" · " stringByAppendingString:T(@"Settings")] : @""] : settings ? T(@"Settings") : nil; cell.detailTextLabel.textColor = UIColor.secondaryLabelColor;
    cell.selectionStyle = settings ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    if (package) { cell.imageView.image = [UIImage systemImageNamed:@"puzzlepiece.extension"]; __weak UITableViewCell *weak = cell; NSString *shown = cell.textLabel.text;
        sources_icon(package, ^(UIImage *image) { UITableViewCell *c = weak; if (!image || ![c.textLabel.text isEqualToString:shown]) return;
            UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(32, 32)];
            c.imageView.image = [r imageWithActions:^(UIGraphicsImageRendererContext *x) { [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 32, 32) cornerRadius:7] addClip]; [image drawInRect:CGRectMake(0, 0, 32, 32)]; }];
            [c setNeedsLayout]; }); }
    UISwitch *sw = [UISwitch new]; sw.on = rl_tweak_on(name);
    [sw addAction:[UIAction actionWithHandler:^(UIAction *a) { BOOL on = ((UISwitch *)a.sender).on; rl_tweak_set(name, on);
        if (package) dispatch_async(rl_tweak_queue(), ^{ script_set_active(name, on); }); }] forControlEvents:UIControlEventValueChanged];
    if (settings) {          // the switch, and a chevron beside it
        UIImageView *chevron = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold]]];
        chevron.tintColor = UIColor.tertiaryLabelColor;
        UIStackView *both = [[UIStackView alloc] initWithArrangedSubviews:@[sw, chevron]]; both.spacing = 10; both.alignment = UIStackViewAlignmentCenter;
        CGSize size = [both systemLayoutSizeFittingSize:UILayoutFittingCompressedSize]; both.frame = (CGRect){CGPointZero, size}; cell.accessoryView = both;
    } else cell.accessoryView = sw;
    return cell;
}
- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    if (ip.section == self.profileSection) { if (!ip.row) [self pickProfile]; return; }
    NSString *name = ip.section ? _installed[ip.row][@"id"] : _names[ip.row];
    if (!ip.section && [prefs_profile(name)[@"enabled"] boolValue]) {
        [self message:T(@"Turn off the profile before editing the original settings.")]; return;
    }
    if (!prefs_schema(name).count) return;
    TweakPrefsViewController *page = [[TweakPrefsViewController alloc] initWithTweak:name]; if (ip.section) page.title = _installed[ip.row][@"name"] ?: name;
    [self.navigationController pushViewController:page animated:YES];
}
- (BOOL)tableView:(UITableView *)tv canEditRowAtIndexPath:(NSIndexPath *)ip { return ip.section == self.profileSection ? ip.row > 0 : ip.section == 1; }
- (UISwipeActionsConfiguration *)tableView:(UITableView *)tv trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)ip {
    if (ip.section == self.profileSection) {
        if (!ip.row) return nil;
        NSString *name = _profiles[ip.row-1][@"tweak"];
        return [UISwipeActionsConfiguration configurationWithActions:@[[UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:T(@"Remove") handler:^(UIContextualAction *a, UIView *v, void (^done)(BOOL)) {
            prefs_save_profile(name, nil); done(YES); [self reload];
        }]]];
    }
    if (ip.section != 1) return nil; NSString *identifier = _installed[ip.row][@"id"];
    return [UISwipeActionsConfiguration configurationWithActions:@[[UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:T(@"Remove") handler:^(UIContextualAction *a, UIView *v, void (^done)(BOOL)) { sources_uninstall(identifier); done(YES); }]]];
}
@end
