/// Interface for objects that can have a name
abstract class INamedContent {
  String? get name; //TODO: should be non-nullable??
  bool get hasValidName;
}
