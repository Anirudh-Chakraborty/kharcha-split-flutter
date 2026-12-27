# Architecture

## Current runtime

The Flutter entry point in `frontend/lib/main.dart` launches MaterialApp with a stateful counter home page. The client has a widget test in `frontend/test/widget_test.dart`. The backend directory holds a placeholder.

## Planned expense write path

A feature widget passes user intent to feature state. A repository maps exact amounts and domain objects to an agreed REST representation. Keep presentation and data code inside the owning feature and share only behavior used across features.

Spring Security authenticates the caller. A REST controller validates and maps the request. A service checks resource permissions, computes splits and coordinates a transaction. Spring Data JPA persists changes in PostgreSQL. The client reconciles its view with the committed result and exposes recoverable errors.

Consult BUSINESS_RULES.md before changing arithmetic, API_CONTRACT.md before integrating clients and DATABASE.md before persistence work.
