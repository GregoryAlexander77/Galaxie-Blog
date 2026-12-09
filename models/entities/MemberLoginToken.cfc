component displayName="MemberLoginToken" persistent="true" table="MemberLoginToken" output="no" hint="A one-time sign-in link sent to a member (2026-10-15). Only a SHA-256 hash of the token is kept; the token itself is only in the email. It works once, for 15 minutes. See models/Members.cfc." {

	property name="MemberLoginTokenId" fieldtype="id" generator="native" setter="false";
	property name="BlogRef" ormtype="int" default="0";
	property name="TokenHash" ormtype="string" length="64" default="";
	property name="Email" ormtype="string" length="255" default="";
	// signIn for now; verifyEmail later (eg. changing the address).
	property name="Purpose" ormtype="string" length="20" default="signIn";
	property name="Expires" ormtype="timestamp";
	property name="Used" ormtype="boolean" default="false";
	property name="RequestIp" ormtype="string" length="64" default="";
	property name="Created" ormtype="timestamp";
}
