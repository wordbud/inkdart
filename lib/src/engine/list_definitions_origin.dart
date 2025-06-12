class ListDefinition {
  final String name;
  final Map<String, int> items;

  ListDefinition(this.name, this.items);
}

class ListDefinitionsOrigin {
  final List<ListDefinition> lists;

  ListDefinitionsOrigin(this.lists);
}
