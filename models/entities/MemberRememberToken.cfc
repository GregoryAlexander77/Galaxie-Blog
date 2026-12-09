component displayName="MemberRememberToken" persistent="true" table="MemberRememberToken" output="no" hint="'Keep me signed in' for a member (2026-10-15): a random token in an HttpOnly cookie, kept here only as a SHA-256 hash. Removed by Sign out (that browser), Sign out everywhere (all of them) and deleting the account. See models/Members.cfc." {

	property name="MemberRememberTokenId" fieldtype="id" generator="native" setter="false";
	property name="BlogRef" ormtype="int" default="0";
	property name="MemberRef" ormtype="int" default="0";
	property name="TokenHash" ormtype="string" length="64" default="";
	property name="Expires" ormtype="timestamp";
	// Shown in the account so a member can recognise their devices.
	property name="UserAgent" ormtype="string" length="255" default="";
	property name="Created" ormtype="timestamp";
	property name="LastUsed" ormtype="timestamp";
}
