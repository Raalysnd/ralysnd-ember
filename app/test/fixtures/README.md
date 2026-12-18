# Test fixtures

`sub_tls_cert.pem` / `sub_tls_key.pem` and
`build2171_tls_cert.pem` / `build2171_tls_key.pem` are
**self-signed, test-only** TLS pairs (CN=localhost and
CN=example.test, issuer = subject, verified with
`openssl verify -CAfile`). They exist so tests can stand up
a local HTTPS server whose certificate is untrusted by
default — exactly what the subscription-pin and
redirect-downgrade tests exercise. The private keys protect
nothing, are referenced only from `app/test/`, and must
never be used by shipped code or any real server. They are
committed (gitignore exception in the repo root) so the CI
test job runs the same tests as a local checkout.
