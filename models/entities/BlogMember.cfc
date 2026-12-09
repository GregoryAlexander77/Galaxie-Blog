component displayName="BlogMember" persistent="true" table="BlogMember" output="no" hint="(Not called Member: MEMBER is a reserved word in Hibernate's query language.) A visitor with a member account (2026-10-15). Members are NOT admin users: they have no role, no capabilities and never reach the admin site. They sign in with a one-time link emailed to them (no passwords). Their bookings, sign-ups and subscriptions are matched by email address. See models/Members.cfc." {

	property name="MemberId" fieldtype="id" generator="native" setter="false";
	property name="BlogRef" ormtype="int" default="0";
	// Lower case, one account per address per blog.
	property name="Email" ormtype="string" length="255" default="";
	property name="EmailVerified" ormtype="boolean" default="false";
	property name="Name" ormtype="string" length="125" default="";
	property name="Phone" ormtype="string" length="50" default="";
	// An IANA time zone (eg. America/Los_Angeles), used to show booking times.
	property name="TimeZone" ormtype="string" length="64" default="";
	// active or blocked (a blocked member can't sign in).
	property name="Status" ormtype="string" length="20" default="active";
	property name="Created" ormtype="timestamp";
	property name="LastSeen" ormtype="timestamp";
}
