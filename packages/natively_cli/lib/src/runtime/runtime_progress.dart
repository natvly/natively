/// Structured progress emitted while the managed runtime is provisioned.
enum RuntimeProgressKind { info, cacheHit, stage, process, success }

class RuntimeProgressEvent {
  const RuntimeProgressEvent({
    required this.kind,
    required this.message,
    this.stage,
    this.totalStages,
    this.source,
  });

  final RuntimeProgressKind kind;
  final String message;
  final int? stage;
  final int? totalStages;

  /// Optional subprocess/source label such as `git`, `android`, or `ios`.
  final String? source;

  bool get isProcessOutput => kind == RuntimeProgressKind.process;
}

typedef RuntimeProgressCallback = void Function(RuntimeProgressEvent event);
