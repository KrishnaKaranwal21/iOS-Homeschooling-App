import Foundation
import Supabase

/// Learnook's Supabase project (sign-in and the social features). The app holds only the project URL and the
/// public anon key: Row Level Security on the server decides what each signed-in parent may read or write.
/// Never put the service-role key or the database password here.
enum Backend {
    /// `learnook-dev`. Switch to the production project's URL and key for App Store builds.
    static let url = URL(string: "https://wvqgfddrnvocchsrwcig.supabase.co")!

    /// The project's public anon key (Project Settings → API keys). Empty until it is added; until then sign-in keeps
    /// using the on-device prototype (`VerifyCodeView.demoCode`).
    static let anonKey = ""

    static var isConfigured: Bool { !anonKey.isEmpty }

    static let client: SupabaseClient? = isConfigured
        ? SupabaseClient(supabaseURL: url, supabaseKey: anonKey)
        : nil
}
