component displayName="Commenter" persistent="true" table="Commenter" output="no" hint="ORM logic for the new Commenter table" {

	property name="CommenterId" fieldtype="id" generator="native" setter="false";
	property name="FirstName" ormtype="string" length="125" default="";
	property name="LastName" ormtype="string" length="125" default="";
	property name="FullName" ormtype="string" length="255" default="";
	property name="Email" ormtype="string" length="150" default="";
	property name="Website" ormtype="string" length="255" default="";
	// We are storing the IP Address and the HTTP User Agent inside this table instead of using the AnonymousUser table as records from the AnonymousUser are only retained for a certain period of time and I want to keep these values stored permanently
	property name="IpAddress" ormtype="string" length="30" default="";
	property name="HttpUserAgent" ormtype="string" length="500" default="";
	property name="Banned" ormtype="boolean" default="false";
	property name="ShadowBanned" ormtype="boolean" default="false";
	property name="TemporaryBan" ormtype="boolean" default="false";
	property name="BanDateStart" ormtype="timestamp";
	property name="BanDateEnd" ormtype="timestamp";
	property name="HideComments" ormtype="boolean" default="false";
	property name="Date" ormtype="timestamp";
}
