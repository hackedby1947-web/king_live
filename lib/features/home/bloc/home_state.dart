part of 'home_bloc.dart';

class HomeState {
  final List<LiveRoom> rooms;
  final bool isLoading;
  final bool hasMore;
  final int page;
  final String? filterType;
  final String? error;
  final String? searchQuery;
  final bool    isSearching;

  const HomeState({
    this.rooms     = const [],
    this.isLoading = false,
    this.hasMore   = true,
    this.page      = 1,
    this.filterType,
    this.error,
    this.searchQuery,
    this.isSearching = false,
  });

  HomeState copyWith({
    List<LiveRoom>? rooms,
    bool? isLoading,
    bool? hasMore,
    int? page,
    String? filterType,
    String? searchQuery,
    bool?   isSearching,
    String? error,
  }) =>
      HomeState(
        rooms:      rooms      ?? this.rooms,
        isLoading:  isLoading  ?? this.isLoading,
        hasMore:    hasMore    ?? this.hasMore,
        page:       page       ?? this.page,
        filterType:  filterType  ?? this.filterType,
        searchQuery: searchQuery ?? this.searchQuery,
        isSearching: isSearching ?? this.isSearching,
        error:      error      ?? this.error,
      );
}
