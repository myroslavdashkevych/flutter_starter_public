import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_starter/domain/_shared/wrapper/pagination/paginated.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/character.dart';
import 'package:flutter_starter/domain/use_case/analytics/track_search_use_case.dart';
import 'package:flutter_starter/domain/use_case/character/get_character_page_use_case.dart';
import 'package:flutter_starter/presentation/character_list/bloc/character_list_bloc.dart';
import 'package:flutter_starter/presentation/character_list/bloc/character_list_event.dart';
import 'package:flutter_starter/presentation/character_list/bloc/character_list_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/character_fixture.dart';
import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/mock.dart';

void main() {
  late MockCharacterRepository repository;

  const failure = Failure.network();
  const tick = Duration(milliseconds: 1);
  final afterDebounce = CharacterListBloc.searchDebounce + tick;
  final firstPage = testPage(1, ids: [1, 2]);
  final loaded = CharacterListState(
    status: CharacterListStatus.loaded,
    characters: firstPage.items,
    page: 1,
    hasMore: true,
    generation: 1,
  );

  CharacterListBloc build() => CharacterListBloc(
    GetCharacterPageUseCase(repository),
    TrackSearchUseCase(FakeAnalyticsRepository()),
  );

  void stubPage(
    int page,
    Future<Result<Paginated<Character>>> Function() answer, {
    String? query,
    bool forceRefresh = false,
  }) {
    when(
      () => repository.getPage(
        page: page,
        query: query,
        forceRefresh: forceRefresh,
      ),
    ).thenAnswer((_) => answer());
  }

  /// Closes [bloc] inside the fake zone, so no timer outlives the test.
  void closeIn(FakeAsync async, CharacterListBloc bloc) {
    unawaited(bloc.close());
    async.flushMicrotasks();
  }

  setUp(() {
    repository = MockCharacterRepository();
  });

  group('load', () {
    blocTest<CharacterListBloc, CharacterListState>(
      'emits loading, then the first page',
      setUp: () => stubPage(1, () async => Ok(firstPage)),
      build: build,
      act: (bloc) => bloc.add(const CharacterListLoadRequested()),
      expect: () => [const CharacterListState(generation: 1), loaded],
    );

    blocTest<CharacterListBloc, CharacterListState>(
      'CHR-7.1: emits the failure, and retry loads again',
      setUp: () => stubPage(1, () async => const Err(failure)),
      build: build,
      act: (bloc) async {
        bloc.add(const CharacterListLoadRequested());
        await Future<void>.delayed(Duration.zero);
        stubPage(1, () async => Ok(firstPage));
        bloc.add(const CharacterListLoadRequested());
      },
      expect: () => [
        const CharacterListState(generation: 1),
        const CharacterListState(
          status: CharacterListStatus.failure,
          failure: failure,
          generation: 1,
        ),
        const CharacterListState(generation: 2),
        loaded.copyWith(generation: 2),
      ],
    );

    blocTest<CharacterListBloc, CharacterListState>(
      'CHR-6.1: an empty result is a loaded state without characters',
      setUp: () =>
          stubPage(1, () async => Ok(testPage(1, ids: [], hasMore: false))),
      build: build,
      act: (bloc) => bloc.add(const CharacterListLoadRequested()),
      expect: () => [
        const CharacterListState(generation: 1),
        const CharacterListState(
          status: CharacterListStatus.loaded,
          page: 1,
          generation: 1,
        ),
      ],
    );

    final slowFirst = Completer<Result<Paginated<Character>>>();
    blocTest<CharacterListBloc, CharacterListState>(
      'a new load replaces a running one without waiting for it',
      setUp: () => stubPage(1, () => slowFirst.future),
      build: build,
      act: (bloc) async {
        bloc.add(const CharacterListLoadRequested());
        await Future<void>.delayed(Duration.zero);
        stubPage(1, () async => Ok(firstPage));
        bloc.add(const CharacterListLoadRequested());
        await Future<void>.delayed(Duration.zero);
        slowFirst.complete(Ok(testPage(1, ids: [9])));
      },
      expect: () => [
        const CharacterListState(generation: 1),
        const CharacterListState(generation: 2),
        loaded.copyWith(generation: 2),
      ],
    );
  });

  group('search', () {
    test('CHR-2.1, CHR-2.2: debounces typing and restarts pagination with the last query', () {
      fakeAsync((async) {
        stubPage(
          1,
          () async => Ok(testPage(1, ids: [3], hasMore: false)),
          query: 'rick',
        );
        final bloc = build()..emit(loaded.copyWith(page: 4));
        final states = <CharacterListState>[];
        bloc.stream.listen(states.add);

        bloc
          ..add(const CharacterListSearchChanged('r'))
          ..add(const CharacterListSearchChanged('ri'))
          ..add(const CharacterListSearchChanged('rick'));
        async.elapse(CharacterListBloc.searchDebounce - tick);
        expect(states, isEmpty);
        async.elapse(tick);

        expect(states, [
          const CharacterListState(query: 'rick', generation: 2),
          CharacterListState(
            status: CharacterListStatus.loaded,
            query: 'rick',
            characters: [testCharacter(3)],
            page: 1,
            generation: 2,
          ),
        ]);
        verify(() => repository.getPage(page: 1, query: 'rick')).called(1);
        verifyNever(() => repository.getPage(page: 1, query: 'r'));
        closeIn(async, bloc);
      });
    });

    test('an unchanged query does nothing', () {
      fakeAsync((async) {
        final bloc = build()..emit(loaded.copyWith(query: 'rick'));
        final states = <CharacterListState>[];
        bloc.stream.listen(states.add);

        bloc.add(const CharacterListSearchChanged('rick'));
        async.elapse(afterDebounce);

        expect(states, isEmpty);
        closeIn(async, bloc);
      });
    });

    test('CHR-5.1: a slower earlier search cannot replace a newer one', () {
      fakeAsync((async) {
        final slow = Completer<Result<Paginated<Character>>>();
        stubPage(1, () => slow.future, query: 'a');
        stubPage(1, () async => Ok(testPage(1, ids: [9])), query: 'b');
        final bloc = build();

        bloc.add(const CharacterListSearchChanged('a'));
        async.elapse(afterDebounce);
        bloc.add(const CharacterListSearchChanged('b'));
        async.elapse(afterDebounce);
        slow.complete(Ok(testPage(1, ids: [8])));
        async.flushMicrotasks();

        expect(bloc.state.query, 'b');
        expect(bloc.state.characters, [testCharacter(9)]);
        closeIn(async, bloc);
      });
    });
  });

  group('search analytics', () {
    late FakeAnalyticsRepository analytics;

    setUp(() {
      analytics = FakeAnalyticsRepository();
      stubPage(1, () async => Ok(firstPage), query: 'rick');
      stubPage(1, () async => Ok(firstPage));
    });

    /// Runs [body] on fake time with a Bloc that logs to [analytics].
    void withBloc(void Function(FakeAsync async, CharacterListBloc bloc) body) {
      fakeAsync((async) {
        final bloc = CharacterListBloc(
          GetCharacterPageUseCase(repository),
          TrackSearchUseCase(analytics),
        );
        body(async, bloc);
        closeIn(async, bloc);
      });
    }

    void search(FakeAsync async, CharacterListBloc bloc, String query) {
      bloc.add(CharacterListSearchChanged(query));
      async.elapse(afterDebounce);
    }

    test('CHR-17.1: logs only the term that remains after the debounce', () {
      withBloc((async, bloc) {
        bloc
          ..add(const CharacterListSearchChanged('r'))
          ..add(const CharacterListSearchChanged('ri'));
        search(async, bloc, 'rick');

        expect(analytics.events, [const AnalyticsEvent.searched(term: 'rick')]);
      });
    });

    test('CHR-17.2: clearing the field or repeating the term logs nothing', () {
      withBloc((async, bloc) {
        search(async, bloc, 'rick');
        search(async, bloc, 'rick');
        search(async, bloc, '');

        expect(analytics.events, hasLength(1));
      });
    });
  });

  group('next page', () {
    blocTest<CharacterListBloc, CharacterListState>(
      'CHR-3.1: appends the next page',
      setUp: () =>
          stubPage(2, () async => Ok(testPage(2, ids: [3], hasMore: false))),
      build: build,
      seed: () => loaded,
      act: (bloc) => bloc.add(const CharacterListNextPageRequested()),
      expect: () => [
        loaded.copyWith(isLoadingMore: true),
        loaded.copyWith(
          characters: [testCharacter(1), testCharacter(2), testCharacter(3)],
          page: 2,
          hasMore: false,
        ),
      ],
    );

    blocTest<CharacterListBloc, CharacterListState>(
      'CHR-7.2: a failure keeps the list, and retry clears it',
      setUp: () => stubPage(2, () async => const Err(failure)),
      build: build,
      seed: () => loaded,
      act: (bloc) async {
        bloc.add(const CharacterListNextPageRequested());
        await Future<void>.delayed(Duration.zero);
        stubPage(2, () async => Ok(testPage(2, ids: [3])));
        bloc.add(const CharacterListNextPageRequested());
      },
      expect: () => [
        loaded.copyWith(isLoadingMore: true),
        loaded.copyWith(loadMoreFailure: failure),
        loaded.copyWith(isLoadingMore: true),
        loaded.copyWith(
          characters: [testCharacter(1), testCharacter(2), testCharacter(3)],
          page: 2,
        ),
      ],
    );

    test('a request while one is running is ignored', () async {
      final slow = Completer<Result<Paginated<Character>>>();
      stubPage(2, () => slow.future);
      final bloc = build()..emit(loaded);
      addTearDown(bloc.close);

      bloc.add(const CharacterListNextPageRequested());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const CharacterListNextPageRequested());
      await Future<void>.delayed(Duration.zero);

      verify(() => repository.getPage(page: 2)).called(1);
      slow.complete(Ok(testPage(2, ids: [3], hasMore: false)));
    });

    blocTest<CharacterListBloc, CharacterListState>(
      'CHR-3.1: does nothing on the last page',
      build: build,
      seed: () => loaded.copyWith(hasMore: false),
      act: (bloc) => bloc.add(const CharacterListNextPageRequested()),
      expect: () => const <CharacterListState>[],
    );

    test('CHR-5.1: a result arriving after a new search is dropped', () {
      fakeAsync((async) {
        final slow = Completer<Result<Paginated<Character>>>();
        stubPage(2, () => slow.future);
        stubPage(1, () async => Ok(testPage(1, ids: [9])), query: 'rick');
        final bloc = build()..emit(loaded);

        bloc.add(const CharacterListNextPageRequested());
        async.flushMicrotasks();
        bloc.add(const CharacterListSearchChanged('rick'));
        async.elapse(afterDebounce);
        slow.complete(Ok(testPage(2, ids: [3])));
        async.flushMicrotasks();

        expect(bloc.state.query, 'rick');
        expect(bloc.state.characters, [testCharacter(9)]);
        expect(bloc.state.page, 1);
        expect(bloc.state.isLoadingMore, isFalse);
        closeIn(async, bloc);
      });
    });

    test('CHR-5.1: a failure arriving after a refresh is dropped', () async {
      final slow = Completer<Result<Paginated<Character>>>();
      stubPage(2, () => slow.future);
      stubPage(1, () async => Ok(testPage(1, ids: [7])), forceRefresh: true);
      final bloc = build()..emit(loaded);
      addTearDown(bloc.close);

      bloc.add(const CharacterListNextPageRequested());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const CharacterListRefreshRequested());
      await Future<void>.delayed(Duration.zero);
      slow.complete(const Err(failure));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.characters, [testCharacter(7)]);
      expect(bloc.state.page, 1);
      expect(bloc.state.isLoadingMore, isFalse);
      expect(bloc.state.loadMoreFailure, isNull);
    });
  });

  group('refresh', () {
    blocTest<CharacterListBloc, CharacterListState>(
      'CHR-4.1: forces page 1 and replaces the list',
      setUp: () => stubPage(
        1,
        () async => Ok(testPage(1, ids: [7])),
        forceRefresh: true,
      ),
      build: build,
      seed: () => loaded.copyWith(page: 3),
      act: (bloc) => bloc.add(const CharacterListRefreshRequested()),
      expect: () => [
        loaded.copyWith(page: 3, isRefreshing: true, generation: 2),
        loaded.copyWith(characters: [testCharacter(7)], generation: 2),
      ],
    );

    blocTest<CharacterListBloc, CharacterListState>(
      'CHR-19.1: a failure keeps the list and is reported once',
      setUp: () =>
          stubPage(1, () async => const Err(failure), forceRefresh: true),
      build: build,
      seed: () => loaded,
      act: (bloc) async {
        bloc.add(const CharacterListRefreshRequested());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const CharacterListRefreshRequested());
      },
      expect: () => [
        loaded.copyWith(isRefreshing: true, generation: 2),
        loaded.copyWith(refreshFailure: failure, generation: 2),
        loaded.copyWith(isRefreshing: true, generation: 3),
        loaded.copyWith(refreshFailure: failure, generation: 3),
      ],
    );

    blocTest<CharacterListBloc, CharacterListState>(
      'does nothing until the list is loaded',
      build: build,
      act: (bloc) => bloc.add(const CharacterListRefreshRequested()),
      expect: () => const <CharacterListState>[],
    );

    final slowRefresh = Completer<Result<Paginated<Character>>>();
    blocTest<CharacterListBloc, CharacterListState>(
      'a refresh while one runs starts no second request',
      setUp: () => stubPage(1, () => slowRefresh.future, forceRefresh: true),
      build: build,
      seed: () => loaded,
      act: (bloc) async {
        bloc.add(const CharacterListRefreshRequested());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const CharacterListRefreshRequested());
        await Future<void>.delayed(Duration.zero);
        slowRefresh.complete(Ok(testPage(1, ids: [7])));
      },
      expect: () => [
        loaded.copyWith(isRefreshing: true, generation: 2),
        loaded.copyWith(characters: [testCharacter(7)], generation: 2),
      ],
      verify: (_) =>
          verify(() => repository.getPage(page: 1, forceRefresh: true))
              .called(1),
    );

    test('CHR-5.1: a result arriving after a new search is dropped', () {
      fakeAsync((async) {
        final slow = Completer<Result<Paginated<Character>>>();
        stubPage(1, () => slow.future, forceRefresh: true);
        stubPage(1, () async => Ok(testPage(1, ids: [9])), query: 'rick');
        final bloc = build()..emit(loaded);

        bloc.add(const CharacterListRefreshRequested());
        async.flushMicrotasks();
        bloc.add(const CharacterListSearchChanged('rick'));
        async.elapse(afterDebounce);
        slow.complete(Ok(testPage(1, ids: [7])));
        async.flushMicrotasks();

        expect(bloc.state.characters, [testCharacter(9)]);
        expect(bloc.state.isRefreshing, isFalse);
        closeIn(async, bloc);
      });
    });
  });
}
