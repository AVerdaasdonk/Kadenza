//! Signs the JWT that Apple calls a "developer token" (ES256, MusicKit .p8 key).

use base64::{Engine, engine::general_purpose::URL_SAFE_NO_PAD};
use p256::{
    ecdsa::{Signature, SigningKey, signature::Signer},
    pkcs8::DecodePrivateKey,
};
use serde_json::{Value, json};
use std::time::{SystemTime, UNIX_EPOCH};

/// Regenerated on every launch; Apple's maximum is six months.
const LIFETIME_SECONDS: u64 = 14 * 24 * 60 * 60;

pub fn create(private_key_pem: &str, team_id: &str, key_id: &str) -> Result<String, String> {
    let now = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_err(|e| e.to_string())?;
    create_at(private_key_pem, team_id, key_id, now.as_secs())
}

fn create_at(pem: &str, team_id: &str, key_id: &str, now: u64) -> Result<String, String> {
    let key = SigningKey::from_pkcs8_pem(pem)
        .map_err(|_| "This file is not a MusicKit private key (.p8).".to_owned())?;
    let encode = |value: Value| URL_SAFE_NO_PAD.encode(value.to_string());
    let input = format!(
        "{}.{}",
        encode(json!({"alg": "ES256", "kid": key_id})),
        encode(json!({"iss": team_id, "iat": now, "exp": now + LIFETIME_SECONDS})),
    );
    let signature: Signature = key.sign(input.as_bytes());
    Ok(format!(
        "{input}.{}",
        URL_SAFE_NO_PAD.encode(signature.to_bytes())
    ))
}

#[cfg(test)]
mod tests {
    use super::*;
    use p256::ecdsa::{VerifyingKey, signature::Verifier};

    // Throwaway keys, generated with `openssl genpkey` for this test only.
    const P256: &str = include_str!("../tests/p256-test-key.pem");
    const P384: &str = include_str!("../tests/p384-test-key.pem");

    #[test]
    fn signs_verifiable_token() {
        let now = 1_800_000_000;
        let token = create_at(P256, "TEAM123456", "KEY1234567", now).unwrap();
        let parts: Vec<_> = token.split('.').collect();
        let decode = |part: &str| URL_SAFE_NO_PAD.decode(part).unwrap();
        let header: Value = serde_json::from_slice(&decode(parts[0])).unwrap();
        let claims: Value = serde_json::from_slice(&decode(parts[1])).unwrap();

        assert_eq!(header, json!({"alg": "ES256", "kid": "KEY1234567"}));
        assert_eq!(claims["iss"], "TEAM123456");
        assert_eq!(claims["iat"], now);
        let lifetime = claims["exp"].as_u64().unwrap() - now;
        assert!(
            lifetime > 0 && lifetime <= 15_777_000,
            "Apple rejects longer tokens"
        );

        let signature = Signature::from_slice(&decode(parts[2])).unwrap();
        let signed = format!("{}.{}", parts[0], parts[1]);
        let key = SigningKey::from_pkcs8_pem(P256).unwrap();
        VerifyingKey::from(&key)
            .verify(signed.as_bytes(), &signature)
            .unwrap();
    }

    #[test]
    fn rejects_other_keys() {
        for pem in ["", "not a key", P384] {
            assert!(create_at(pem, "TEAM123456", "KEY1234567", 0).is_err());
        }
    }
}
