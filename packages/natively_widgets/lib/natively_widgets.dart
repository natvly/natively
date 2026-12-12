/// Natively Widgets library.
///
/// Architecturally owns the platform-adaptive composition widgets, developer-facing
/// layout widgets, and adapters connecting framework and layout trees.
///
/// See `docs/MODULE_BOUNDARIES.md` and `ARCHITECTURE.md`.
library;

export 'package:natively_layout/natively_layout.dart'
    show
        Axis,
        CrossAxisAlignment,
        FlexFit,
        FlexParentData,
        MainAxisAlignment,
        MainAxisSize,
        StackFit,
        StackParentData,
        TextDirection,
        VerticalDirection;
export 'package:natively_native_model/natively_native_model.dart'
    show
        NavigationPresentation,
        IOSSheetOptions,
        IOSSheetDetent,
        AndroidSheetOptions,
        AndroidSheetState,
        AndroidSheetStop;

export 'src/align.dart';
export 'src/animated_size.dart' show AnimatedSize;
export 'src/aspect_ratio.dart';
export 'src/autofill.dart';
export 'src/borders.dart';
export 'src/box_shadow.dart';
export 'src/button.dart';
export 'src/button_style.dart';
export 'src/center.dart';
export 'src/circular_progress_indicator.dart';
export 'src/clip_widgets.dart' hide ClipPath;
export 'src/color_resolution.dart' show resolveColor;
export 'src/constrained_box.dart';
export 'src/container.dart';
export 'src/curves.dart';
export 'src/decorated_box.dart';
export 'src/decoration.dart';
export 'src/decoration_image.dart';
export 'src/default_text_style.dart';
export 'src/directionality.dart';
export 'src/divider.dart';
export 'src/divider_theme.dart';
export 'src/flex.dart';
export 'src/focus_node.dart';
export 'src/form.dart';
export 'src/fractionally_sized_box.dart';
export 'src/glass.dart';
export 'src/gradients.dart';
export 'src/grid_view.dart';
export 'src/icon.dart' hide ComposedIconHost;
export 'src/icon_button_theme.dart';
export 'src/image.dart';
export 'src/implicit_layout_animation.dart';
export 'src/indexed_stack.dart' show IndexedStack;
export 'src/inline_span.dart';
export 'src/input_decoration.dart';
export 'src/label_button_themes.dart';
export 'src/layout_builder.dart';
export 'src/layout_element.dart';
export 'src/lazy_viewport.dart' hide PlainUIKitLazyScrollView;
export 'src/linear_progress_indicator.dart' show LinearProgressIndicator;
export 'src/list_tile.dart' show IOSListTileStyle, IOSTextStyle, ListTile;
export 'src/list_view.dart';
export 'src/listenable_builder.dart';
export 'src/media_query.dart' hide mediaQueryDataFromNativeSnapshot;
export 'src/multi_child_layout_widget.dart';
export 'src/native_control.dart'
    show NativeControlElement, NativeControlRoot, NativeControlRootElement;
export 'src/native_environment.dart' show snapshotToMediaQueryData;
export 'src/native_theme.dart'
    show ButtonThemeData, GroupedListThemeData, Theme, ThemeData, ThemeMode;
export 'src/color_scheme.dart';
export 'src/navigation/android_navigation_bar_appearance.dart';
export 'src/navigation/activity.dart'
    show associateNavigationContentFailure, describeNavigationContentFailure;
export 'src/navigation/navigation_shell.dart'
    show
        IOSNavigationBarOptions,
        IOSNavigationBarBadgeAppearance,
        IOSNavigationBarAppearance,
        IOSNavigationBarThemeData,
        IOSNavigationBarCustomization,
        IOSTabCustomization,
        IOSTabCustomizationPlacement,
        IOSNavigationSidebarGroup,
        IOSNavigationSidebarSection,
        IOSTabAccessoryPlacement,
        IOSTabBarMinimizeBehavior,
        IOSTabPresentation,
        NavigationBar,
        NavigationBarTheme,
        NavigationBarBadgeAppearance,
        NavigationBarThemeData,
        NavigationBranch,
        NavigationDestination,
        standaloneAccessoryLayoutRoot,
        NavigationDestinationLabelBehavior,
        NavigationShell;
export 'src/navigation/navigator.dart' hide validatePairedSidebarLocations;
export 'src/navigation/transaction.dart'
    show NavigationFailure, isReportedNavigationFailure;
export 'src/orientation.dart';
export 'src/padding.dart';
export 'src/page_view.dart';
export 'src/parent_data_widget.dart';
export 'src/refresh_indicator.dart' show RefreshController, RefreshIndicator;
export 'src/safe_area.dart';
export 'src/scaffold.dart' hide OrdinaryPageBody, PairedLegacyAccessoryBody;
export 'src/scroll_controller.dart' hide NativelyPagePosition;
export 'src/scroll_view.dart';
export 'src/scrollbar.dart';
export 'src/section.dart' show Section;
export 'src/segmented_button.dart' show ButtonSegment, SegmentedButton;
export 'src/selectable_text.dart';
export 'src/single_child_scroll_view.dart';
export 'src/sized_box.dart';
export 'src/slider.dart' show Slider;
export 'src/sliver_child_delegate.dart';
export 'src/sliver_grid_delegate.dart';
export 'src/stack.dart';
export 'src/text.dart';
@Deprecated('Use the corresponding IOSButton type.')
export 'src/text_button.dart'
    show
        IOSIconButtonConfiguration,
        IOSIconButtonStyle,
        IOSIconButtonAppearance;

export 'src/text_button.dart'
    hide
        IOSIconButtonConfiguration,
        IOSIconButtonStyle,
        IOSIconButtonAppearance,
        measureCollapsedAppBarHeight,
        isDefaultListTileAccessory,
        PairedNavigationSearchControl;
export 'src/text_button_theme.dart';
export 'src/app_bar_theme.dart'
    show AppBarTheme, AppBarThemeData, AndroidAppBarThemeData, IconThemeData;
export 'src/text_editing_controller.dart';
export 'src/text_field.dart';
export 'src/text_form_field.dart';
export 'src/text_input_configuration.dart';
export 'src/text_input_formatter.dart';
export 'src/text_overflow.dart';
export 'src/text_scaler.dart' hide validatedScaledFontSize;
export 'src/text_style.dart';
export 'src/time_of_day.dart' show DayPeriod, TimeOfDay;
export 'src/transform.dart';
export 'src/value_listenable_builder.dart';

export 'src/widget_state.dart';
export 'src/wrap.dart';
