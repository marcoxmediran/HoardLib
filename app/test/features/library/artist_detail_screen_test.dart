import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoardlib/core/storage/storage_service.dart';
import 'package:hoardlib/features/library/models/artist.dart';
import 'package:hoardlib/features/library/presentation/screens/artist_detail_screen.dart';
import 'package:hoardlib/features/library/providers/library_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<StorageService> createStorage() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  testWidgets('shows friendly Artist Not Found view on HTTP 404', (
    WidgetTester tester,
  ) async {
    final storage = await createStorage();
    final requestOptions = RequestOptions(path: '/api/artists/99');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          artistDetailProvider(99).overrideWith(
            (ref) => Future.error(
              DioException(
                requestOptions: requestOptions,
                type: DioExceptionType.badResponse,
                response: Response<dynamic>(
                  requestOptions: requestOptions,
                  statusCode: 404,
                ),
              ),
            ),
          ),
        ],
        child: const MaterialApp(
          home: ArtistDetailScreen(artistId: 99, artistName: 'Orphaned Artist'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Artist Not Found'), findsOneWidget);
    expect(
      find.text('This artist is no longer in your HoardLib library.'),
      findsOneWidget,
    );
    expect(find.text('Go Back'), findsOneWidget);
    expect(find.textContaining('DioException'), findsNothing);
  });

  testWidgets('shows ServerUnreachableView on network error', (
    WidgetTester tester,
  ) async {
    final storage = await createStorage();
    final requestOptions = RequestOptions(path: '/api/artists/12');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          artistDetailProvider(12).overrideWith(
            (ref) => Future.error(
              DioException(
                requestOptions: requestOptions,
                type: DioExceptionType.connectionError,
              ),
            ),
          ),
        ],
        child: const MaterialApp(
          home: ArtistDetailScreen(artistId: 12, artistName: 'Offline Artist'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
    expect(find.text('Cannot reach HoardLib Server'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('shows clean empty state when artist has no albums', (
    WidgetTester tester,
  ) async {
    final storage = await createStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          artistDetailProvider(5).overrideWith(
            (ref) async => const Artist(id: 5, name: 'Empty Artist'),
          ),
        ],
        child: const MaterialApp(
          home: ArtistDetailScreen(artistId: 5, artistName: 'Empty Artist'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No Albums Found'), findsOneWidget);
    expect(
      find.text('This artist currently has no albums in your library.'),
      findsOneWidget,
    );
  });
}
