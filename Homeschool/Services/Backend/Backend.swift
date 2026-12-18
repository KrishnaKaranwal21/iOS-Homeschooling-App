import Foundation
import Supabase

/// Learnook's Supabase project (sign-in and the social features). The app holds only the project URL and the
/// public anon key: Row Level Security on the server decides what each signed-in parent may read or write.
/// Never put the service-role key or the database password here.
enum Backend {
    /// `learnook-dev`. Switch to the production project's URL and key for App Store builds.
    static let url = URL(string: "https://wvqgfddrnvocchsrwcig.supabase.co")!

    /// The project's public anon key (Project Settings → API keys). Safe in the app: RLS protects the data.
    /// Empty would switch sign-in back to the on-device prototype (`VerifyCodeView.demoCode`).
    static let anonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Ind2cWdmZGRybnZvY2Noc3J3Y2lnIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTc2MjI0ODIsImV4cCI6MjExMzE5ODQ4Mn0.jBLDUs0Shshz78WdHk8hV16K882Exiq6E6sfWeqsufE"

    static var isConfigured: Bool { !anonKey.isEmpty }

    static let client: SupabaseClient? = isConfigured
        ? SupabaseClient(supabaseURL: url, supabaseKey: anonKey)
        : nil
}
