component displayName="ApiToken" persistent="true" table="ApiToken" output="no" hint="A token for the public API (2026-11-23, Integrations window): who it is for, what it may read, and when it was last used. Only a hash of the token is kept; the token itself is shown once, when it is made." {

	property name="ApiTokenId" fieldtype="id" generator="native" setter="false";
	property name="BlogRef" ormtype="int" default="0";
	// What the owner called it ("My phone app").
	property name="Name" ormtype="string" length="100" default="";
	// SHA-256 of the token, lower-case hex. The token can't be read back from it.
	property name="TokenHash" ormtype="string" length="64" default="";
	// The first characters of the token, so the window can show which one it is ("glx_3f9a...").
	property name="TokenStart" ormtype="string" length="12" default="";
	// What it may read beyond the public parts, as a comma list: comments, changes.
	property name="Scopes" ormtype="string" length="500" default="";
	// Web sites whose pages may call the API with this token from the browser (CORS), one per line or comma. Empty = none.
	property name="AllowedOrigins" ormtype="string" length="1000" default="";
	// The user the token works for, when it may change things (2026-12-09): it can do what that user's roles allow, narrowed by its
	// scopes. Empty for a token that only reads.
	property name="UserRef" ormtype="int";
	// The authors it may write drafts for (2026-12-09), a comma list of user ids. Empty: only its own user.
	property name="AuthorIds" ormtype="string" length="500" default="";
	property name="Created" ormtype="timestamp";
	property name="LastUsed" ormtype="timestamp";
	// Set when revoked; a revoked token is refused at once.
	property name="RevokedAt" ormtype="timestamp";
}
