/// How a list of files is ordered. Folders always come before files.
enum SortBy { name, newest, largest }

/// One row to sort: a folder or a file from the vault or the phone.
typedef Sortable = ({String name, DateTime date, int size});

int Function(Sortable a, Sortable b) comparatorFor(SortBy by) => switch (by) {
  SortBy.name => (a, b) => compareNames(a.name, b.name),
  SortBy.newest => (a, b) {
    final c = b.date.compareTo(a.date);
    return c != 0 ? c : compareNames(a.name, b.name);
  },
  SortBy.largest => (a, b) {
    final c = b.size.compareTo(a.size);
    return c != 0 ? c : compareNames(a.name, b.name);
  },
};

/// [items] in the order [by] asks for, read through [of].
List<T> sorted<T>(Iterable<T> items, SortBy by, Sortable Function(T) of) {
  final compare = comparatorFor(by);
  return items.toList()..sort((a, b) => compare(of(a), of(b)));
}

/// Names the way people read them: case ignored, and "file2" before
/// "file10".
int compareNames(String a, String b) {
  final x = a.toLowerCase(), y = b.toLowerCase();
  var i = 0, j = 0;
  while (i < x.length && j < y.length) {
    final cx = x.codeUnitAt(i), cy = y.codeUnitAt(j);
    if (_isDigit(cx) && _isDigit(cy)) {
      var ei = i, ej = j;
      while (ei < x.length && _isDigit(x.codeUnitAt(ei))) {
        ei++;
      }
      while (ej < y.length && _isDigit(y.codeUnitAt(ej))) {
        ej++;
      }
      final nx = x.substring(i, ei).replaceFirst(RegExp(r'^0+(?=\d)'), '');
      final ny = y.substring(j, ej).replaceFirst(RegExp(r'^0+(?=\d)'), '');
      if (nx.length != ny.length) return nx.length.compareTo(ny.length);
      final c = nx.compareTo(ny);
      if (c != 0) return c;
      i = ei;
      j = ej;
    } else {
      if (cx != cy) return cx.compareTo(cy);
      i++;
      j++;
    }
  }
  final rest = (x.length - i).compareTo(y.length - j);
  return rest != 0 ? rest : a.compareTo(b);
}

bool _isDigit(int c) => c >= 0x30 && c <= 0x39;
