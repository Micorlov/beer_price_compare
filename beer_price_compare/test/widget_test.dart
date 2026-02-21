import 'package:beer_price_compare/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders search form', (tester) async {
    await tester.pumpWidget(const BeerPriceApp());

    expect(find.text('אופן חיפוש'), findsOneWidget);
    expect(find.text('עיר'), findsOneWidget);
    expect(find.text('סוג בירה'), findsOneWidget);
    expect(find.text('סוג אריזה'), findsOneWidget);
    expect(find.text('השווה מחירים'), findsOneWidget);
    expect(find.text('איפוס'), findsOneWidget);
  });

  test('matches six-pack even without explicit 330 in name', () {
    final matches = OfficialRetailRepository.matchesPackageMetadata(
      packageType: BeerPackageType.sixPack330,
      itemName: 'בירה גולדסטאר שישייה',
      manufacturerDescription: 'גולדסטאר ח"פ 330 בקבוק שישייה',
      quantityRaw: '1.98',
      unitQty: 'ליטרים',
      unitOfMeasure: 'ליטר',
    );
    expect(matches, isTrue);
  });

  test('does not match can six-pack for bottle six-pack filter', () {
    final matches = OfficialRetailRepository.matchesPackageMetadata(
      packageType: BeerPackageType.sixPack330,
      itemName: 'בירה גולדסטאר שישיית פחיות',
      manufacturerDescription: '6 פחיות',
      quantityRaw: '1.98',
      unitQty: 'ליטרים',
      unitOfMeasure: 'ליטר',
    );
    expect(matches, isFalse);
  });

  test('matches 500ml bottle and excludes 500ml can', () {
    final bottleMatch = OfficialRetailRepository.matchesPackageMetadata(
      packageType: BeerPackageType.bottle500,
      itemName: 'בירה גולדסטאר 500 בק',
      manufacturerDescription: 'בקבוק חוזר 500',
      quantityRaw: '500',
      unitQty: 'מיליליטרים',
      unitOfMeasure: '100 מ"ל',
    );
    final canMatch = OfficialRetailRepository.matchesPackageMetadata(
      packageType: BeerPackageType.bottle500,
      itemName: 'בירה גולדסטאר 500 פח',
      manufacturerDescription: 'פחית 500',
      quantityRaw: '500',
      unitQty: 'מיליליטרים',
      unitOfMeasure: '100 מ"ל',
    );

    expect(bottleMatch, isTrue);
    expect(canMatch, isFalse);
  });

  test('matches 330ml bottle and excludes can/six-pack', () {
    final bottleMatch = OfficialRetailRepository.matchesPackageMetadata(
      packageType: BeerPackageType.bottle330,
      itemName: 'בירה גולדסטאר בקבוק 330',
      manufacturerDescription: 'בקבוק חוזר 330',
      quantityRaw: '330',
      unitQty: 'מיליליטרים',
      unitOfMeasure: '100 מ"ל',
    );
    final canMatch = OfficialRetailRepository.matchesPackageMetadata(
      packageType: BeerPackageType.bottle330,
      itemName: 'בירה גולדסטאר פחית 330',
      manufacturerDescription: 'פחית 330',
      quantityRaw: '330',
      unitQty: 'מיליליטרים',
      unitOfMeasure: '100 מ"ל',
    );
    final sixPackMatch = OfficialRetailRepository.matchesPackageMetadata(
      packageType: BeerPackageType.bottle330,
      itemName: 'בירה גולדסטאר שישייה',
      manufacturerDescription: 'גולדסטאר בקבוק 330 שישייה',
      quantityRaw: '1.98',
      unitQty: 'ליטרים',
      unitOfMeasure: 'ליטר',
    );

    expect(bottleMatch, isTrue);
    expect(canMatch, isFalse);
    expect(sixPackMatch, isFalse);
  });

  test('computes cheapest, most expensive and difference percent', () {
    final metrics = PriceSpreadMetrics.fromPrices(<StorePrice>[
      const StorePrice(
        chainName: 'רשת א',
        storeName: 'סניף 1',
        address: 'כתובת 1',
        price: 10,
      ),
      const StorePrice(
        chainName: 'רשת ב',
        storeName: 'סניף 2',
        address: 'כתובת 2',
        price: 12.5,
      ),
      const StorePrice(
        chainName: 'רשת ג',
        storeName: 'סניף 3',
        address: 'כתובת 3',
        price: 15,
      ),
    ]);

    expect(metrics.cheapest.storeName, 'סניף 1');
    expect(metrics.mostExpensive.storeName, 'סניף 3');
    expect(metrics.differencePercent, 50);
  });
}
