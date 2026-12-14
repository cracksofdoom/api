# @smqr/core

Builds and verifies SMQR profile E codes: Ed25519-signed EMVCo merchant QR payloads (tags 80 and 81), with Z85, CRC, geohash and JWKS helpers. It passes the published test vectors and rebuilds vector E2 byte for byte (`npm test` here, or `make test-lib` from the API root).

This folder is the canonical copy. The API uses it as an npm workspace. The other two projects carry copies so that they build on their own:

| Project | Copy | Refresh with |
|---|---|---|
| smqr-mobile | `vendor/smqr/` | `npm run sync-smqr` |
| smqr-website | `src/smqr/` (the verifier files only) | `npm run sync-verifier` |

Both scripts read from `../smqr-api/packages/smqr` by default; set `SMQR_CORE_DIR` to point elsewhere. After changing anything here, run the scripts in both projects and commit the copies there.
