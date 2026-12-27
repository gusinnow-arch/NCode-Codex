//! Typed unavailable behavior until a native provider is available for this platform.

use crate::*;

pub(crate) struct UnsupportedProvider;

fn unavailable() -> UserVerificationError {
    UserVerificationError::Unavailable {
        reason: UserVerificationUnavailableReason::ProviderUnavailable,
        message: "this platform does not support user verification".to_string(),
    }
}

impl UserVerificationProvider for UnsupportedProvider {
    fn status(
        &self,
        guard: &UserVerificationRequestGuard,
    ) -> Result<UserVerificationStatus, UserVerificationError> {
        guard.check()?;
        Ok(UserVerificationStatus {
            credential: None,
            unavailable_reason: Some(UserVerificationUnavailableReason::ProviderUnavailable),
            unavailable_message: Some(
                "this platform does not support user verification".to_string(),
            ),
        })
    }

    fn ensure_key(
        &self,
        guard: &UserVerificationRequestGuard,
    ) -> Result<UserVerificationKeyCreation, UserVerificationError> {
        guard.check()?;
        Err(unavailable())
    }

    fn delete(
        &self,
        guard: &UserVerificationRequestGuard,
    ) -> Result<UserVerificationKeyDeletion, UserVerificationError> {
        guard.check()?;
        Err(unavailable())
    }

    fn verify(
        &self,
        _request: &UserVerificationRequest,
        guard: &UserVerificationRequestGuard,
    ) -> Result<UserVerificationProof, UserVerificationError> {
        guard.check()?;
        Err(unavailable())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use pretty_assertions::assert_eq;

    #[test]
    fn unavailable_provider_never_approves_a_challenge() -> Result<(), UserVerificationError> {
        let provider = platform_provider(UserVerificationKeyNamespace::new("test-account"));
        let guard = UserVerificationRequestGuard::default();
        assert!(!platform_supported());
        assert!(!device_supported());
        let status = provider.status(&guard)?;
        assert_eq!(
            status.unavailable_reason,
            Some(UserVerificationUnavailableReason::ProviderUnavailable)
        );
        let request = UserVerificationRequest {
            challenge: vec![1],
            title: "Test".into(),
            description: "Check unavailable provider".into(),
        };
        assert_eq!(provider.verify(&request, &guard), Err(unavailable()));
        guard.cancel();
        assert!(matches!(
            provider.status(&guard),
            Err(UserVerificationError::Cancelled { .. })
        ));
        Ok(())
    }
}
