import {readFileSync} from 'node:fs';
import {join} from 'node:path';

import {escapeHtml as escape, layout} from './template.mjs';

const index = '/contracts/api-usage/';
const testingGuide = '/test-your-app/#replace-a-service-in-a-headless-test';
const catalogs = new Set(['Icons', 'SFSymbols']);
const calls = new Set([2, 8, 10, 21]);
const testing = {
  IngressBridgeBindings: 'Supply a test ingress boundary when an integration fixture needs to receive platform events.',
  NativelySession: 'Inspect or close the session created by runApp in an integration fixture.',
  activeSessionForTesting: 'Read the session after starting the application in the fixture.',
  clearBootstrapTestOverrides: 'Reset the injected services in tearDown so the next test starts with defaults.',
  setBootstrapTestOverrides: 'Install test services before calling runApp. Reuse no override across tests.',
};

const fieldNotes = {
  'AutofillGroupState.register.client': 'Register the mounted editor with its nearest autofill group.',
  'TextFormField.new.autovalidateMode': 'Choose when to run validation automatically. Use disabled for explicit validation.',
  'TextFormField.new.enabled': 'Set false to disable editing and automatic validation for this field.',
  'TextFormField.new.errorBuilder': 'Build the error widget from the field context and validation message.',
  'TextFormField.new.forceErrorText': 'Provide an external error such as a server rejection. Clear it to resume normal validation.',
  'TextFormField.new.initialValue': 'Set the starting text when the field owns its controller. Omit when supplying a controller.',
  'TextFormField.new.onSaved': 'Receive the current field value when the enclosing form is saved.',
  'TextFormField.new.validator': 'Return an error message or null for a valid field.',

  'AlertDialog.isSupported.requireAndroidBinding': 'Check for the Android host supporting application-provided Material bindings.',
  'showDialog.androidBinding': 'Select a per-presentation Android Material binding for retained widget content.',
  'AndroidAlertDialogOptions.binding': 'Resolve this binding on the Android Application for a stock alert.',
  'AlertDialogAction.label.label': 'Set the visible native button text and accessible name.',
  'AlertDialogAction.submit.label': 'Set the label of the action that captures input on dismissal.',
  'AlertDialogAction.submit.result': 'Receive this action token alongside the submitted fields or checked indices.',
  'AlertDialogController.setActionEnabled.index': 'Use the zero-based declaration index, regardless of visual button order.',
  'AlertDialogController.setActionEnabled.enabled': 'Enable or disable the existing native action.',
  'AlertDialogController.setIOSPreferredAction.index': 'Emphasize this UIKit action or pass null to clear the preference.',
  'AlertDialogController.updateText.title': 'Replace the existing title without disturbing input.',
  'AlertDialogController.updateText.content': 'Replace the existing message without disturbing input.',
  'AlertDialog.isSupported.requireNativeInput': 'Require native field and choice submission support.',
  'AlertDialog.isSupported.requireLiveUpdates': 'Require a paired host that updates an open stock alert.',
  'AlertDialog.isSupported.requireAndroidOptions': 'Require Android with extended Material options.',
  'showDatePicker.firstDate': 'Supply the inclusive first selectable Gregorian civil day; its time of day is ignored.',
  'showDatePicker.lastDate': 'Supply the inclusive last selectable Gregorian civil day, on or after firstDate.',
  'showDatePicker.initialDate': 'Optionally select a civil day within the inclusive bounds; omission starts without a selection.',
  'showTimePicker.initialTime': 'Supply the initial wall-clock hour and minute, independent of timezone.',
  'TimeOfDay.fromDateTime.time': 'Read the supplied DateTime hour and minute fields; no timezone conversion is performed.',
  'Color.new.value': 'Interpret the lower 32 bits as an sRGB 0xAARRGGBB value.',
  'Color.getAlphaFromOpacity.opacity': 'Supply a finite opacity; it is clamped to zero through one, then rounded to eight-bit alpha.',
  'Color.withAlpha.a': 'Replace alpha using the lower eight bits; the legacy operation quantizes other channels into sRGB.',
  'Color.withRed.r': 'Replace red using the lower eight bits; the legacy operation quantizes other channels into sRGB.',
  'Color.withGreen.g': 'Replace green using the lower eight bits; the legacy operation quantizes other channels into sRGB.',
  'Color.withBlue.b': 'Replace blue using the lower eight bits; the legacy operation quantizes other channels into sRGB.',
  'Color.from.alpha': 'Supply unquantized alpha from zero through one.',
  'Color.from.red': 'Supply the floating red component in the declared color space.',
  'Color.from.green': 'Supply the floating green component in the declared color space.',
  'Color.from.blue': 'Supply the floating blue component in the declared color space.',
  'Color.from.colorSpace': 'Declare sRGB, extendedSRGB or displayP3; components are not silently relabeled.',
  'Color.fromARGB.a': 'Supply eight-bit alpha; the lower eight bits are used.',
  'Color.fromARGB.r': 'Supply eight-bit red; the lower eight bits are used.',
  'Color.fromARGB.g': 'Supply eight-bit green; the lower eight bits are used.',
  'Color.fromARGB.b': 'Supply eight-bit blue; the lower eight bits are used.',
  'Color.fromRGBO.r': 'Supply eight-bit red; the lower eight bits are used.',
  'Color.fromRGBO.g': 'Supply eight-bit green; the lower eight bits are used.',
  'Color.fromRGBO.b': 'Supply eight-bit blue; the lower eight bits are used.',
  'Color.withValues.colorSpace': 'Convert after replacing components in the original space; native operands remain adaptive.',
  'Color.withValues.alpha': 'Replace alpha without eight-bit quantization; native operands remain adaptive.',
  'Color.androidSystem.color': 'Choose a public Android OS semantic role from AndroidSystemColor.',
  'Color.androidSystem.fallback': 'Supply the iOS color and the Android resource-unavailable alternative; a UIKit declaration remains native on iOS.',
  'Color.androidSystem.appearance': 'Follow the destination Android appearance by default, or request its native light or dark resource without changing the app.',
  'Color.androidPalette.palette': 'Choose the exact native Android accent, neutral or error palette family.',
  'Color.androidPalette.shade': 'Choose an Android resource suffix, such as shade500; this is not a Material swatch key.',
  'Color.androidPalette.fallback': 'Supply the iOS color and older-Android alternative when the OS palette resource is absent.',
  'Color.androidTheme.color': 'Choose an attribute from the destination native Android theme and its overlays, not the Dart ColorScheme.',
  'Color.androidTheme.fallback': 'Supply the iOS color and undefined-native-attribute alternative.',
  'Color.iosSystem.color': 'Choose a genuine UIKit named color from IOSSystemColor.',
  'Color.iosSystem._fallback': 'Supply the Android alternative; Android declarations can remain native in this fallback.',
  'Color.iosSystem.fallback': 'Supply the Android alternative; Android declarations can remain native in this fallback.',
  'Color.lerp.x': 'Supply the first color, or null to interpolate only the other color alpha.',
  'Color.lerp.y': 'Supply the second color, or null to interpolate only the other color alpha.',
  'Color.alphaBlend.foreground': 'Supply the unpremultiplied foreground for source-over composition.',
  'Color.alphaBlend.background': 'Supply the background beneath the foreground.',
  'ColorSwatch.new.primary': 'Supply the primary sRGB ARGB value of this swatch.',
  'ColorSwatch.new._swatch': 'Supply the immutable map from shade keys to colors.',
  'ColorSwatch.new.swatch': 'Supply the immutable map from shade keys to colors.',
  'MaterialColor.new.primary': 'Supply the palette primary sRGB ARGB value, conventionally shade500.',
  'MaterialAccentColor.new.primary': 'Supply the accent palette primary sRGB ARGB value, conventionally shade200.',

  'AndroidSheetStop.height.logicalPixels': 'Supply a finite positive viewport height in logical units.',
  'AndroidSheetStop.fraction.fraction': 'Supply a fraction in (0, 1]. One uses the full native extent.',
  'AndroidSheetOptions.new.stops': 'Supply the resting positions, or omit them to keep the native settings.',
  'AndroidSheetOptions.new.initialStop': 'Choose one of the supplied stops at opening.',
  'Border.all.width': 'Use the same stroke width in logical units on all edges.',
  'CachedIntrinsicMeasurementService.measureNavigationBar.width': 'Measure or reuse navigation bar metrics for this logical width.',
  'FfiMeasurementService.measureNavigationBar.width': 'Measure the navigation bar on the host at this logical width.',
  'IntrinsicMeasurementService.measureNavigationBar.width': 'Supply the logical width at which the selected host fits the navigation bar.',
  'AndroidNavigationBarAppearance.activeLabelStyle': 'Use a native Material text role for the selected destination label.',
  'AndroidNavigationBarAppearance.inactiveLabelStyle': 'Use a native Material text role for labels of unselected destinations.',
  'AndroidNavigationBarAppearance.iconColor': 'Resolve Android icon tint by selected and disabled state as needed.',
  'AndroidNavigationBarAppearance.indicatorHeight': 'Override the Android active indicator height on hosts with appearance capability 3 or later.',
  'AndroidNavigationBarAppearance.itemPaddingBottom': 'Override the bottom inset of Android navigation items on hosts with appearance capability 3 or later.',
  'IOSNavigationBarCustomization.id': 'Keep this ID stable for a given bar so the native customization can be restored.',
  'IOSTabCustomization.allowsHiding': 'Allow the user to hide this destination through the iPad tab customization UI.',
  'IOSTabCustomization.hiddenByDefault': 'Start the destination hidden when there is no saved customization. The user can restore it when hiding is allowed.',
  'IOSTabCustomization.placement': 'Choose where the tab can be placed in the customizable iPad tab presentation.',
  'Icon.mirrored': 'Read whether the resolved icon is mirrored for its current direction policy and reading direction.',
  'Icon.resolvedSize': 'Read the resolved icon size, including the default when size is omitted.',
  'IconData.selector': 'Read the Material glyph selector used by the Android icon path. Prefer a named Icons constant in app composition.',
  'WidgetStatePropertyAll.value': 'Read the value returned for every widget state.',
  'MeasurementResult.paragraph': 'Carry a measured paragraph result back to the caller. Use the paragraph metrics supplied by the selected measurement service.',
  'FfiMeasurementService.new': 'Create the native measurement implementation around the transport supplied by your host integration.',
  'FfiMeasurementService.transport': 'Read the transport in use by the native measurement implementation.',
  'FfiMeasurementService.nativeCrossingCount': 'Inspect how many native requests passed through this measurement implementation.',
  'Element.hasFailedBuildInSubtree': 'Check whether the subtree currently retains a failed build before attempting recovery.',
  'Element.permitBuildRecovery': 'Allow a later build to recover from a retained failure. Use this from the framework recovery path.',
  'Element.retainBuildFailure': 'Record failure for recovery or inspection through the framework error path.',
  'TextButton.createConfiguredElement': 'Select the element used for a configured native button. Application code constructs TextButton.',
  'TextField.callbacks': 'Register the native control callbacks. In app code supply onChanged, onSubmitted and other constructor callbacks.',
  'TextField.computeProperties': 'Resolve field properties in the current widget context. Supply decoration and editing options through the constructor.',
  'TextField.createLayoutNode': 'Create the native field layout node when mounting the widget.',
  'TextField.properties': 'Read the base control properties. App widgets configure the field through TextField.',
  'TextField.updateLayoutNode': 'Refresh an existing field layout node after configuration changes.',
  'TextField.viewType': 'Identify the native text input control managed by the framework.',
  'NativelySession.bindings': 'Read the host bindings installed for the fixture.',
  'NativelySession.consumer': 'Inspect the consumer receiving application updates in this session.',
  'NativelySession.engine': 'Inspect the engine installed in the integration fixture.',
  'NativelySession.eventBridge': 'Inspect the ingress boundary attached to the fixture.',
  'NativelySession.isClosed': 'Check whether the session has already closed.',
  'NativelySession.layoutOwner': 'Inspect the layout owner for this session when testing integration boundaries.',
  'NativelySession.measurementCache': 'Check measurement caching in the headless fixture.',
  'NativelySession.measurementService': 'Read the session’s injected or platform measurement service.',
  'NativelySession.reportMetrics': 'Report a new viewport in a test fixture to exercise application relayout.',
  'NativelySession.rootElement': 'Inspect the mounted application root in a framework integration test.',
  'NativelySession.runtimeSession': 'Inspect the injected runtime session under test.',
};

const argumentNotes = {
  autofillId: 'Use the registered editor identifier within this autofill group.',
  contentInsetAdjustmentBehavior: 'Choose how UIKit adds safe-area insets independently of primary selection. Omit to retain the route default.',
  newValue: 'Read the proposed edit, including UTF-16 selection and composing ranges, after preceding formatters.',
  formatFunction: 'Return the editing value to accept for a user edit. Preserve active composition unless intentionally transforming it.',

  routeSettings: 'Attach optional route metadata to the native presentation; it does not register a route path.',
  itemCount: 'Supply the number of indexed children; the builder receives indices in this range.',
  onPageChanged: 'Receive the newly selected page index from native paging.',
  findItemIndexCallback: 'Return the current index for a stable existing item key after a reorder.',
  itemBuilder: 'Build the indexed child lazily when the owning viewport requests it.',
  findChildIndexCallback: 'Return the current index of an existing keyed child after reordering, or null if it was removed.',
  separatorBuilder: 'Build the separator between adjacent indexed items.',
  useRootNavigator: 'Choose the outermost Navigator when true, or the nearest Navigator when false.',
  fallback: 'Supply the explicit alternative used when the selected native source is unavailable on this platform.',
  swatch: 'Supply the immutable shade-to-color map.',
  _swatch: 'Supply the immutable shade-to-color map.',
  a: 'Supply the first interpolation endpoint; check this operation nullable-endpoint contract.',
  b: 'Supply the second interpolation endpoint; check this operation nullable-endpoint contract.',
  opacity: 'Supply a finite opacity from zero to one.',

  a: 'Supply the start value for this interpolation.',
  b: 'Supply the end value for this interpolation.',
  key: 'Use a stable key for a child that can move or be replaced among siblings.',
  child: 'Supply the widget this component wraps.',
  children: 'Provide the child widgets in display order.',
  context: 'Use the mounted BuildContext for the widget that is reading or invoking the API.',
  other: 'Pass the second value to compare or combine with the receiver.',
  app: 'Supply the root widget of the application.',
  bindings: 'Supply the mock host bindings before starting the test app.',
  adapter: 'Supply the fixture runtime instead of the regular device runtime.',
  viewportSize: 'Give a headless fixture a known logical viewport size.',
  measurementService: 'Supply deterministic intrinsic measurements in a headless fixture.',
  environmentSnapshot: 'Provide the initial device settings to simulate in the fixture.',
  clipboardService: 'Inject a test clipboard instead of reading or writing the device clipboard.',
  ingressBridge: 'Attach the fixture ingress to simulate events received from the platform.',
  linkConfiguration: 'Configure the link handling used by the test application.',
  _map: 'Provide ordered constraints and associated values for resolving widget state.',
  _value: 'Supply the initial value exposed by this notifier.',
  acknowledge: 'Record that an ingress delivery has been consumed.',
  add: 'Pass true to add this state or false to remove it.',
  angle: 'Supply the finite rotation angle in radians.',
  aspect: 'Give the inherited model aspect that should trigger a rebuild of this dependent.',
  bind: 'Register the notification callback that wakes the fixture when a delivery becomes available.',
  borderSide: 'Supply the stroke to use for the border.',
  bottom: 'Set the physical inset from the bottom edge.',
  button: 'Provide the immutable configuration this button element will mount.',
  buttonSize: 'Provide the enclosing button’s default icon size when the icon has no size of its own.',
  cacheExtent: 'Set the forward and backward cache distance in logical pixels.',
  callback: 'Return the value to use for the supplied widget states.',
  childAspectRatio: 'Set a tile’s cross-axis extent divided by its main-axis extent when mainAxisExtent is absent.',
  client: 'Pass the exact mounted editor client managed by the focus node.',
  close: 'Release the fixture’s event source when the ingress boundary closes.',
  color: 'Set the concrete color painted by this option.',
  colors: 'Supply the gradient colors in order, with at least two entries.',
  configuration: 'Supply the native control configuration to measure.',
  constraints: 'Pass the starting limits to adjust the constraint calculation.',
  controller: 'Supply the controller for this component. Create and dispose a caller-owned controller with your State.',
  crossAxisAlignment: 'Choose how the parent places each child across the main axis.',
  crossAxisCount: 'Set the positive number of tiles across the available width or height.',
  crossAxisSpacing: 'Set the logical gap between tiles across the grid.',
  curve: 'Choose a supported native scroll curve, such as Curves.easeOut.',
  data: 'Supply the environment values to install for this update.',
  dimension: 'Supply the same logical extent for the square’s width and height.',
  direction: 'Resolve start and end against this text direction.',
  duration: 'Supply the duration of the native scroll animation.',
  dynamicSchemeVariant: 'Select the palette generation variant used with this seed color.',
  enableFeedback: 'Choose whether the shared button style requests platform interaction feedback where applied.',
  error: 'Use the delivered image error to choose a meaningful fallback.',
  expectedParent: 'Pass the previously known element parent when detaching from the native lease.',
  extentAtIndex: 'Use the supplied UTF-16 position to extend the selection to include that position.',
  flex: 'Set this child’s relative share of finite remaining main-axis space.',
  fn: 'Update the State synchronously inside this callback before scheduling the rebuild.',
  fontSize: 'Pass the logical font size before text scaling.',
  frame: 'Handle null while the image is pending and 0 when its first static frame arrives.',
  heightFactor: 'When set, multiply the child’s height by this value, subject to the parent’s constraints.',
  keyboardDismissBehavior: 'Set manual, onDrag or interactive keyboard dismissal. UIKit supports reversible interactive dragging. Android dismisses at the start of the drag.',
  layoutNode: 'Update the existing layout object with the current widget configuration.',
  left: 'Set the physical inset from the left edge.',
  listener: 'Pass the callback to register, or pass the same instance later to remove it.',
  mainAxisAlignment: 'Allocate leftover space along the parent’s main axis.',
  mainAxisExtent: 'Set the main-axis tile size directly. When set, it takes precedence over childAspectRatio.',
  mainAxisSize: 'Choose whether the parent uses available main-axis space or wraps its children, subject to constraints.',
  mainAxisSpacing: 'Set the logical gap between rows along the scrolling axis.',
  maxHeight: 'Limit the logical height available for native measurement.',
  maxScaleFactor: 'Bound the top of the text scaling range.',
  minScaleFactor: 'Bound the bottom of the text scaling range.',
  name: 'Match the declared route name or use the exact managed asset key for Image.asset.',
  navigator: 'Use the NavigatorState that is generating the initial routes.',
  newApp: 'Provide the next root widget to install in this test session.',
  newSlot: 'Pass the child’s target slot in its parent’s ordered children.',
  newWidget: 'Supply the new immutable configuration when reconciling an element.',
  nextRoute: 'Read the neighboring route sent by the navigator lifecycle callback.',
  node: 'Pass the existing mounted layout node for the context update.',
  offset: 'Translate the painted child by this logical x/y delta.',
  oldChild: 'Pass the mounted child under consideration for replacement.',
  oldChildren: 'Pass the previous mounted child list for matching against new configurations.',
  oldDelegate: 'Compare against the former delegate to decide whether children or tile geometry need recalculation.',
  oldWidget: 'Compare this former configuration with the current one before notifying dependents or updating state.',
  operation: 'Use the operation identifier to add useful context to error reports.',
  operand: 'Supply the scalar used by this geometry arithmetic operator.',
  overrideSize: 'Provide the explicit size that takes precedence over the icon and enclosing button defaults.',
  padding: 'Set the logical inset between the content and its viewport. See the guide for main-axis system inset behavior.',
  parent: 'Pass or inspect the parent that owns this child or its layout data.',
  path: 'Supply a concrete path including any query string to resolve against the route tree.',
  pathParameters: 'Supply decoded values for the named route’s variable path segments.',
  primary: 'Opt into primary scroll behavior only when eligible. An explicit controller or shrinkWrap can disqualify that behavior.',
  queryParameters: 'Supply decoded values as lists to allow repeated query keys.',
  readInitial: 'Return the fixture’s cold-start input, or null when the app opens without one.',
  readNext: 'Return the next queued delivery, or null when the queue is empty.',
  rect: 'Use this rectangle as the input bounds in the geometry operation.',
  removeBottom: 'Clear the consumed bottom side for descendants.',
  removeLeft: 'Clear the consumed left side for descendants.',
  removeRight: 'Clear the consumed right side for descendants.',
  removeTop: 'Clear the consumed top side for descendants.',
  request: 'Supply the measurement input for one control.',
  requests: 'Supply inputs in the order their measured results should be returned.',
  reverse: 'Reverse layout direction along the scrolling axis independently of end anchoring.',
  right: 'Set the physical inset from the right edge.',
  root: 'Pass the mounted root that owns native controls for this widget.',
  rootNavigator: 'Use the outermost Navigator when true. The default uses the nearest one.',
  scale: 'Supply a uniform paint scale when scaling both axes together.',
  scaleX: 'Supply the horizontal paint scale when scaling axes separately.',
  scaleY: 'Supply the vertical paint scale when scaling axes separately.',
  scopeRoot: 'Use this element as the root of the subtree membership check.',
  scrollDirection: 'Choose the main axis along which the viewport scrolls.',
  search: 'Supply one results source and an AppBarSearchController for the native Search destination.',
  section: 'Inspect this sidebar section before allowing the iPad selection.',
  settings: 'Attach route metadata such as a name or arguments. This does not register a Router path.',
  shrinkWrap: 'Size the viewport to the content within the parent’s constraints. An unbounded axis can require measuring every child.',
  side: 'Supply the border stroke for the shape or local button configuration.',
  size: 'Use the logical input size for this geometry operation.',
  snapshot: 'Supply the current environment or committed route snapshot to the receiving integration callback.',
  spacing: 'Set a fixed logical gap between adjacent children along the main axis.',
  src: 'Supply a reachable HTTP or HTTPS image URL.',
  stackSize: 'Supply the Stack’s resolved size when computing positioned-child constraints.',
  stackTrace: 'Allow for null because the image loader can report a failure without a Dart stack trace.',
  state: 'Inspect the resolved route state to decide whether to allow the location or return a redirect.',
  states: 'Pass the active widget states used to resolve this value.',
  stops: 'Set one ordered position per color or omit the list for evenly spaced colors.',
  style: 'Supply the style applied by this configuration. A TextSpan inherits unspecified values from its parent span.',
  t: 'Set the interpolation factor. Zero selects a and one selects b.',
  textDirection: 'Set the reading direction when the transform or layout depends on start and end.',
  tileMode: 'Use TileMode.clamp for supported native gradient painting.',
  top: 'Set the physical inset from the top edge.',
  transform: 'Use GradientRotation for the supported finite two-dimensional gradient transform.',
  transport: 'Pass the host transport that can return native measurement results.',
  v: 'Supply the value to store at this row and column of the matrix.',
  value: 'Supply the initial value or the next resolved value accepted by this function.',
  verticalDirection: 'Choose whether vertical placement orders children from top or bottom.',
  visitor: 'Inspect each immediate child through the supplied callback.',
  wasSynchronouslyLoaded: 'This static image path reports false for the first frame.',
  weight: 'Use the bundled Material glyph’s normal weight. Apply iOS symbol weight through the iOS configuration where supported.',
  widthFactor: 'When set, multiply the child’s width by this value, subject to the parent’s constraints.',
  width: 'Supply the logical width for the operation. When constructing or tightening constraints, use a finite target size where the parent permits it.',
  height: 'Supply the logical height for the operation. When constructing or tightening constraints, use a finite target size where the parent permits it.',
  keepsEndVisible: 'Start at the end and follow viewport or content changes while already there. An active gesture or explicit scroll command takes precedence.',
  foregroundColor: 'Set the ordinary foreground for the button’s content where the native mapping applies.',
  backgroundColor: 'Set the button background in the enabled state where the platform profile uses one.',
  disabledForegroundColor: 'Set the content color resolved for a disabled button.',
  disabledBackgroundColor: 'Set the background color resolved for a disabled button.',
  overlayColor: 'Supply the shared interaction-overlay color. Check the platform style for applicable native states.',
  textStyle: 'Supply the local button label typography. Check shared style and platform-specific precedence.',
  minimumSize: 'Set the minimum visual fitting size within the parent’s constraints.',
  fixedSize: 'Request a fixed visual fitting size within the parent’s constraints.',
  maximumSize: 'Limit the largest visual fitting size within the parent’s constraints.',
  alignment: 'Align the button content within the available native fitting area.',
  iconColor: 'Supply the shared preferred glyph tint where the selected native control uses it.',
  disabledIconColor: 'Supply the shared glyph tint for the disabled state.',
  iconSize: 'Request the glyph size independently of the button’s overall size.',
  iconAlignment: 'Place the icon before or after the label in reading order.',
  shape: 'Choose a natively supported outline shape for the configured control.',
  visualDensity: 'Adjust the shared fitting density. Explicit iOS configuration and AppBar hosting have their own precedence.',
  tapTargetSize: 'Choose the requested interaction allocation independently of the visible fitting size.',
};

const entities = {amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' '};

function plain(html) {
  return html.replace(/<[^>]+>/g, '')
    .replace(/&(amp|lt|gt|quot|apos|nbsp|#\d+|#x[\da-f]+);/gi, (_, token) => {
      if (token.startsWith('#x')) return String.fromCodePoint(Number.parseInt(token.slice(2), 16));
      if (token.startsWith('#')) return String.fromCodePoint(Number.parseInt(token.slice(1), 10));
      return entities[token.toLowerCase()];
    })
    .replace(/\s+/g, ' ').trim();
}

function publicName(item) {
  if (item.kind === 2 || item.enclosedBy?.kind === 9) return item.name;
  return `${item.enclosedBy.name}.${item.name}`;
}

function memberId(name) {
  return 'member-' + [...name].map((char) => /[a-zA-Z0-9_.-]/.test(char)
    ? char : `~${char.codePointAt(0).toString(16)}~`).join('');
}

function signatureOf(html, item) {
  const signature = /<section class="multi-line-signature">([\s\S]+?)<\/section>/.exec(html)?.[1];
  if (!signature && calls.has(item.kind)) {
    throw new Error(`Missing callable declaration: ${item.qualifiedName}`);
  }
  if (!signature) return {declaration: '', parameters: []};

  const parameters = [];
  let depth = 0;
  let start;
  for (const token of signature.matchAll(/<ol\b[^>]*>|<\/ol>|<li><span class="parameter" id="[^"]+">|<\/li>/g)) {
    const [tag] = token;
    if (tag.startsWith('<ol')) depth++;
    else if (tag === '</ol>') depth--;
    else if (depth === 1 && tag.startsWith('<li>')) start = token.index + tag.length;
    else if (depth === 1 && start !== undefined) {
      const markup = signature.slice(start, token.index);
      const name = /<span class="parameter-name">([^<]+)<\/span>/.exec(markup)?.[1];
      if (!name) throw new Error(`Missing parameter name for ${item.qualifiedName}`);
      parameters.push({name, declaration: plain(markup).replace(/,$/, '')});
      start = undefined;
    }
  }
  if (start !== undefined || depth !== 0) {
    throw new Error(`Unable to read every argument for ${item.qualifiedName}`);
  }
  const record = signature.includes('class="field-name"');
  if (!parameters.length && (record || signature.includes('class="parameter-name"'))) {
    const tokenClass = record ? 'field' : 'parameter';
    let spanDepth = 0;
    let parameterDepth;
    for (const token of signature.matchAll(/<span\b[^>]*>|<\/span>/g)) {
      const [tag] = token;
      if (tag.startsWith('<span')) {
        spanDepth++;
        if (tag.startsWith(`<span class="${tokenClass}"`) && parameterDepth === undefined) {
          parameterDepth = spanDepth;
          start = token.index + tag.length;
        }
      } else {
        if (spanDepth === parameterDepth) {
          const markup = signature.slice(start, token.index);
          const name = new RegExp(`<span class="${tokenClass}-name">([^<]+)</span>`).exec(markup)?.[1];
          if (name) parameters.push({name, declaration: plain(markup).replace(/[,}]$/, '')});
          parameterDepth = undefined;
        }
        spanDepth--;
      }
    }
    if (!parameters.length) throw new Error(`Missing callback arguments for ${item.qualifiedName}`);
  }

  const declaration = plain(signature.replace(/<div class="features">[\s\S]*?<\/div>/g, '')
    .replace(/<ol class="annotation-list">[\s\S]*?<\/ol>/g, '')
    .replaceAll('</li>', '</li> ')).replace(/\s+([)}\]])/g, '$1');
  return {declaration, parameters};
}

function integrationMember(owner, name) {
  return /^(createElement|createConfiguredElement|createLayoutNode|updateLayoutNode|computeProperties|viewType|callbacks|properties|debug\w+|performRebuild|updateRenderObject|operator ==|hashCode|runtimeType|noSuchMethod|toString)/.test(name)
    && !['Clipboard', 'RouterDriver'].includes(owner);
}

function noteFor(item, owner, html) {
  const name = publicName(item);
  const explicit = fieldNotes[name] || (item.qualifiedName.startsWith('testing.') && testing[name]);
  const description = /<section class="desc markdown">([\s\S]*?)<\/section>/.exec(html)?.[1] || '';
  const paragraphs = [...description.matchAll(/<p>([\s\S]*?)<\/p>/g)]
    .map(([, value]) => plain(value)).filter(Boolean);
  const suitable = paragraphs.filter((line) => !/\b(?:ADR[- ]\d|opcodes?|FFI|reconciliation pass|mutation batch)\b/i.test(line));
  if (explicit) return {summary: explicit, paragraphs: suitable};
  if (/MeasurementService$/.test(owner) && /^measure/.test(item.name) && !suitable.length) {
    const control = item.name.replace(/^measure|Batch$/g, '').replace(/([a-z])([A-Z])/g, '$1 $2').toLowerCase();
    const request = item.name.endsWith('Batch') ? 'several requests, in request order' : 'a single request';
    return {summary: `Return intrinsic ${control} metrics for ${request}. Use the test fixture service to supply repeatable sizes.`, paragraphs: []};
  }
  if (item.kind === 2 && !suitable.length) {
    return {summary: `Construct ${owner} with the options below. Follow the guide for placement, defaults and runtime limits.`, paragraphs};
  }
  const summary = suitable.slice(0, 3).join(' ') ||
    (integrationMember(owner, item.name)
      ? 'This member participates in the framework lifecycle or Dart object protocol. Follow the linked integration or widget guide for the normal entry point.'
      : 'See the linked guide for how this option is used and which hosts apply it.');
  return {summary, paragraphs};
}

function optionNote(member, parameter, fields) {
  const explicit = fieldNotes[`${member.name}.${parameter}`];
  const direct = fields.get(parameter);
  const detail = member.paragraphs.find((p) => new RegExp(`\\b${parameter}\\b`).test(p));
  const note = explicit || direct?.summary || detail || argumentNotes[parameter];
  if (!note) throw new Error(`Missing usage note for ${member.name}.${parameter}`);
  return note;
}

function renderMember(member, fields) {
  const {id, name, summary, guideUrl, guideLabel, declaration, parameters} = member;
  const rows = parameters.map(({name: parameter, declaration}) => {
    const note = optionNote(member, parameter, fields);
    return `<tr id="${memberId(`${name}.${parameter}`)}"><th scope="row"><code>${escape(parameter)}</code></th><td><code>${escape(declaration)}</code></td><td>${escape(note)}</td></tr>`;
  });
  const table = rows.length
    ? `<div class="table-scroll member-options" tabindex="0" role="group" aria-label="${escape(name)} arguments">
       <table><thead><tr><th scope="col">Argument</th><th scope="col">Declaration</th><th scope="col">Use</th></tr></thead>
       <tbody>${rows.join('')}</tbody></table></div>` : '';
  return `<section class="api-member">
    <h3 id="${id}"><code>${escape(name)}</code><a class="permalink" href="#${id}" aria-label="Link to ${escape(name)}">#</a></h3>
    <p>${escape(summary)}</p>
    ${declaration ? `<p class="member-signature"><code>${escape(declaration)}</code></p>` : ''}
    ${table}
    <p><a href="${guideUrl}">${guideLabel}</a></p>
  </section>`;
}

function catalogPage(root, items, record, write) {
  const url = index + root + '/';
  const ios = root === 'SFSymbols';
  const description = ios
    ? 'Choose a named UIKit symbol. Supply an older symbol as a fallback when the preferred name is unavailable on your supported runtime.'
    : 'Choose a named Material icon. Pair it with an SF Symbol when the iOS action needs its own artwork.';
  const symbolList = items.map(({name, desc}) => {
    record(root, name, url, desc ? plain(desc) : description);
    return `<li id="${memberId(`${root}.${name}`)}"><code>${escape(`${root}.${name}`)}</code>${ios && desc ? `<small>${escape(plain(desc))}</small>` : ''}</li>`;
  });
  const body = `<p><a href="/actions/#pair-platform-icons-and-provide-a-fallback">Pair platform icons and provide a fallback</a></p>
  <p>Search for the full name, such as <code>${ios ? 'SFSymbols.plus' : 'Icons.add'}</code>, to open its catalog entry.</p>
  <ul class="icon-catalog">${symbolList.join('')}</ul>`;
  write(url + 'index.html', layout({url, title: root, description, category: 'Application API', kind: 'Reference'}, body));
}

export function buildMemberUsage({items, entries, options, apiDirectory, write}) {
  const guides = new Map(entries.map((entry) => [entry.name, entry]));
  const curated = new Map(options.map((entry) => [entry.name, entry.url]));
  const roots = new Map();
  const testingRoots = new Map();
  const urls = new Map();
  const testRows = [];
  const search = [];
  const iconSearch = {Icons: [], SFSymbols: []};
  const status = {members: 0, parameters: 0, catalog: 0, testing: 0};
  const publishedNames = new Set();
  for (const item of items) {
    const testingItem = item.qualifiedName.startsWith('testing.');
    const topLevel = item.enclosedBy?.kind === 9;
    if (testingItem && topLevel && !testing[item.name]) throw new Error(`Unclassified testing export ${item.name}`);
    const root = topLevel ? item.name : item.enclosedBy?.name;
    if (!root || (!testingItem && !guides.has(root))) {
      throw new Error(`Missing usage scope for ${item.qualifiedName}`);
    }
    const group = testingItem ? testingRoots : roots;
    if (!group.has(root)) group.set(root, []);
    if (!topLevel || testingItem || calls.has(item.kind)) group.get(root).push(item);
  }

  function indexCatalog(root, name, url, description) {
    iconSearch[root].push([`${root}.${name} · Usage`, `${url}#${memberId(`${root}.${name}`)}`, 'Usage', description.slice(0, 180)]);
    status.catalog++;
  }

  for (const [group, testOnly] of [[roots, false], [testingRoots, true]]) {
    for (const [root, items] of group) {
      if (!items.length) continue;
      const url = testOnly ? `${index}testing/${root}/` : `${index}${root}/`;
      if (testOnly) testRows.push([root, url]);
      else urls.set(root, url);
      if (catalogs.has(root)) {
        catalogPage(root, items, indexCatalog, write);
        continue;
      }
      const scope = testOnly ? {coverage: 'extension', url: testingGuide} : guides.get(root);
      const label = testOnly ? 'Testing and extension API' : scope.coverage === 'extension'
        ? 'Framework and integration extension' : scope.coverage === 'legacy' ? 'Legacy API' : 'Application API';
      const constructors = new Set(items.filter((item) => item.kind === 2).map(publicName));
      const members = items.map((item) => {
        const name = publicName(item);
        const html = readFileSync(join(apiDirectory, item.href), 'utf8');
        const searchName = item.kind !== 2 && constructors.has(name) ? `${name} property` : name;
        const id = memberId(searchName);
        const {declaration, parameters} = signatureOf(html, item);
        const lifecycle = item.overriddenDepth > 0 || integrationMember(root, item.name);
        return {
          item, name, searchName, id, declaration, parameters, ...noteFor(item, root, html),
          lifecycle,
          guideUrl: curated.get(name) || scope.url,
          guideLabel: testOnly ? 'Follow the headless test walkthrough' : 'Open the related example and platform guidance',
        };
      });
      const fields = new Map(members.filter(({item}) => item.kind === 16).map((member) => [member.item.name, member]));
      for (const member of members) {
        const {name, searchName, id, summary, parameters, item} = member;
        const prefix = testOnly ? 'testing.' : '';
        function add(title, anchor, description) {
          const qualified = prefix + title;
          if (publishedNames.has(qualified)) throw new Error(`Duplicate option ${qualified}`);
          publishedNames.add(qualified);
          search.push([`${qualified} · Usage`, `${url}#${anchor}`, 'Usage', description.slice(0, 200)]);
        }
        if (!curated.has(searchName) && (item.enclosedBy?.kind !== 9 || testOnly)) add(searchName, id, summary);
        if (testOnly) status.testing++;
        else if (item.enclosedBy?.kind !== 9) status.members++;
        for (const {name: parameter} of parameters) {
          const title = `${name}.${parameter}`;
          add(title, memberId(title), optionNote(member, parameter, fields));
          status.parameters++;
        }
      }
      const blocks = [
        ['Constructors and application options', members.filter((member) => !member.lifecycle)],
        ['Inherited and framework members', members.filter((member) => member.lifecycle)],
      ];
      const description = testOnly
        ? `Use ${root} in test setup with package:natively/testing.dart.`
        : `Look up ${root} constructors, options and actions alongside the guide that uses them.`;
      const headings = blocks.flatMap(([title, list], i) => list.length ? [{title, id: `members-${i}`, depth: 2}] : []);
      const body = `<p><a href="${index}">Browse the usage inventory</a> · <a href="${scope.url}">Open the usage guide</a></p>
      ${scope.coverage === 'legacy' ? '<p>For new code, use the replacements explained in the guide.</p>' : ''}
      ${blocks.map(([title, list], i) => list.length ? `<h2 id="members-${i}">${title}</h2>
      ${i === 1 ? '<p>These members are available to subclass implementers or inherited from Dart. Ordinary app composition uses the constructors and options above.</p>' : ''}
      ${list.map((member) => renderMember(member, fields)).join('')}` : '').join('')}`;
      write(url + 'index.html', layout({url, title: `${root} usage`, description, category: label, kind: 'Reference', wideArticle: true}, body, {headings}));
    }
  }

  for (const [root, rows] of Object.entries(iconSearch)) write(`/icon-search-${root}.json`, JSON.stringify(rows));
  const expected = items.filter((item) => item.enclosedBy?.kind !== 9 || item.qualifiedName.startsWith('testing.')).length;
  if (status.members + status.catalog + status.testing !== expected) throw new Error('Usage inventory has unclassified members.');
  return {urls, testRows, search, status};
}
