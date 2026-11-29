import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirku/core/motion/motion.dart';

void main() {
  group('Motion System Unit & Widget Tests', () {
    testWidgets('SpringButton renders and responds to tap', (tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpringButton(
                onPressed: () => tapped = true,
                child: const Text('Bayar'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Bayar'), findsOneWidget);

      // Tap on button
      await tester.tap(find.text('Bayar'));
      await tester.pumpAndSettle();

      expect(tapped, isTrue);
    });

    testWidgets('BouncyCard renders child and fires onTap', (tester) async {
      bool cardTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: BouncyCard(
                onTap: () => cardTapped = true,
                child: const Text('Produk Kopi'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Produk Kopi'), findsOneWidget);

      await tester.tap(find.text('Produk Kopi'));
      await tester.pumpAndSettle();

      expect(cardTapped, isTrue);
    });

    testWidgets('AnimatedCounter displays string value', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: AnimatedCounter(
                value: 'Rp 25.000',
              ),
            ),
          ),
        ),
      );

      expect(find.text('Rp 25.000'), findsOneWidget);
    });

    testWidgets('AnimatedBadgeCounter displays positive count', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: AnimatedBadgeCounter(
                count: 5,
              ),
            ),
          ),
        ),
      );

      expect(find.text('5'), findsOneWidget);
    });

    testWidgets('ShimmerSkeleton factories render cleanly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ShimmerSkeleton.line(width: 100),
                ShimmerSkeleton.avatar(size: 40),
                ShimmerSkeleton.card(width: 150, height: 100),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(ShimmerSkeleton), findsNWidgets(3));
      await tester.pump(const Duration(milliseconds: 200));
    });

    testWidgets('AnimatedItem renders child', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AnimatedItem(
              index: 0,
              child: Text('Item 1'),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Item 1'), findsOneWidget);
    });
  });
}
