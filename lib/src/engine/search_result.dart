import 'object.dart';

class SearchResult {
  final Object? obj;
  final Container? container;
  final bool approximate;

  SearchResult(this.obj, this.container, {this.approximate = false});
}
