/// Default and maximum page sizes for list queries.
const int kDefaultPageSize = 25;
const int kMaxPageSize = 50;

/// Limits [requested] to 1..[kMaxPageSize], using [kDefaultPageSize] when it is null.
int clampPageSize(int? requested) => (requested ?? kDefaultPageSize).clamp(1, kMaxPageSize);

/// Opaque position in a paged query. The Firestore implementations wrap a document snapshot.
abstract interface class PageCursor {}

/// One page of results. [next] is null when there are no more pages.
class Page<T> {
  final List<T> items;
  final PageCursor? next;
  const Page({required this.items, this.next});

  bool get hasMore => next != null;
}
