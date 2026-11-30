# Firebase Auth is shared by both environments, so the runtime accounts get only
# what session cookies need (spec §10.5): creating a session cookie and reading
# a user (also used to check for revoked sessions). Never a broad role such as
# Firebase Authentication Admin: the test runtime must not change or delete users.
resource "google_project_iam_custom_role" "firebase_sessions" {
  role_id     = "twysFirebaseSessions"
  title       = "TWYS Firebase sessions"
  description = "Create Firebase session cookies and read users. Used by the runtime service accounts."
  permissions = [
    "firebaseauth.users.createSession",
    "firebaseauth.users.get",
  ]

  depends_on = [google_project_service.this]
}
