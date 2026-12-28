# Kharcha

Kharcha is an Android-first shared-expense ledger and settlement tracker for groups. See the [V1 specification](docs/PRODUCT_SPECIFICATION.docx), [final rules](docs/BUSINESS_RULES.md) and [roadmap](docs/ROADMAP.md).

## Technology Stack

| Layer | Technology |
|---|---|
| Frontend | Flutter, Dart |
| Backend | Java, Spring Boot |
| Database | PostgreSQL |
| API | REST |
| Authentication | Spring Security, JWT |
| Design | Figma, Google Stitch |
| Version Control | Git, GitHub |

## Repository Structure

```text
kharcha/
├── frontend/    # Flutter application
├── backend/     # Spring Boot backend
├── docs/        # Technical documentation
├── design/      # UI/UX design resources
└── README.md
```

## Getting Started

### Frontend

Prerequisites:

- Flutter SDK
- Android Studio or VS Code
- Android emulator or supported device

Run the application:

```bash
cd frontend
flutter pub get
flutter run
```

Run code analysis and tests:

```bash
flutter analyze
flutter test
```

### Backend

Start PostgreSQL and follow [authentication setup](docs/ARCHITECTURE.md) before launching Flutter.

## Development Status

Phase 2 adds a read-only debt dashboard to email and Google authentication. See [setup](docs/ARCHITECTURE.md) for PostgreSQL, emulator and Google configuration.

## Developer

Anirudh Chakraborty

GitHub: https://github.com/Anirudh-Chakraborty
