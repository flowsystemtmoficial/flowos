# Contrato Técnico: Slot 1 - Company Map
- **Milestone:** M1
- **Responsável:** Arquiteto

## 1. Schema de Dados
```dart
class CompanyMapItem {
  final String id;
  final String companyName;
  final String segment;
  final Map<String, dynamic> canvasData;
}
```

## 2. Endpoints
- `GET /api/alinhamento/company-map` -> `List<CompanyMapItem>`
- `POST /api/alinhamento/company-map` -> `{ success: bool, id: String }`
