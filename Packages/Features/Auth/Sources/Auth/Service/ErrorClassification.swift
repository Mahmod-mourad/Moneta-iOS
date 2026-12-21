import Core

/// Turns what a repository threw into the app's closed set of errors.
///
/// Cancellation is not a failure the person should see, so it is thrown again for the caller to
/// stop on. Anything else that is not an `AppError` is a bug in the layer below, and becomes `.unknown`.
func appError(from error: any Error) throws -> AppError {
    if error is CancellationError { throw error }
    return error as? AppError ?? .unknown
}
