import 'package:equatable/equatable.dart';

import 'container.dart';
import 'object.dart';

/// When looking up content within the story (e.g. in Container.ContentAtPath),
/// the result is generally found, but if the story is modified, then when
/// loading up an old save state, then some old paths may still exist. In this
/// case we try to recover by finding an approximate result by working up the
/// story hierarchy in the path to find the closest valid container. Instead of
/// crashing horribly, we might see some slight oddness in the content, but
/// hopefully it recovers!
class RuntimeSearchResult extends Equatable {
  /// The object the path resolved to, or, when [approximate], the deepest
  /// object along the path that still exists.
  final RuntimeObject? obj;

  /// Whether the path failed to resolve in full, so that [obj] is only the
  /// closest content found.
  final bool approximate;

  const RuntimeSearchResult({this.obj, this.approximate = false});

  RuntimeObject? get correctObj => approximate ? null : obj;
  RuntimeContainer? get container =>
      obj is RuntimeContainer ? obj as RuntimeContainer : null;

  @override
  List<Object?> get props => [obj, approximate];
}
