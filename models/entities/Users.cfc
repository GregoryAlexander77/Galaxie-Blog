component displayName="Users" persistent="true" table="Users" output="no" hint="ORM logic for the new Users table" {

	property name="UserId" fieldtype="id" generator="native" setter="false";
	// Many users per blog.
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	// A psuedo column to extract the user roles.
	property name="UserRoles" singularname="UserRole" ormtype="int" fieldtype="one-to-many" cfc="UserRole" fkcolumn="UserRef" type="array" cascade="all" inverse="true" missingRowIgnored="true";
	property name="MediaRef" ormtype="int" fieldtype="many-to-one" cfc="Media" fkcolumn="MediaRef" cascade="all";
	property name="UserToken" ormtype="string" length="35" default="" hint="";
	property name="FirstName" ormtype="string" default="" length="125";
	property name="LastName" ormtype="string" default="" length="125";
	property name="FullName" ormtype="string" default="" length="255";
	property name="DisplayName" ormtype="string" default="" length="225";
	property name="Email" ormtype="string" default="" length="255";
	property name="DisplayEmailOnBio" ormtype="boolean" default="false";
	property name="Website" ormtype="string" default="" length="255";
	// The ProfileBody can be HTML that creates a page.
	property name="ProfilePicture" ormtype="string" default="" length="255";
	// Long text column. The type of this column is different for each database, so Application.cfc rewrites it to match the database that the blog was installed on (see /models/DatabaseOrmTypes.cfc). This file is shipped set up for SQL Server.
	property name="Biography" ormtype="string" sqltype="nvarchar(max)" default="";
	// Social Media
	property name="FacebookUrl" ormtype="string" default="" length="255";
	property name="LinkedInUrl" ormtype="string" default="" length="255";
	property name="InstagramUrl" ormtype="string" default="" length="255";
	property name="TwitterUrl" ormtype="string" default="" length="255";
	// Account details
	property name="Status" ormtype="string" default="" length="255";
	// An email can be used as the user name. Authentication may be broken out into a new table eventually.
	property name="UserName" ormtype="string" default="" length="255";
	property name="Password" ormtype="string" default="" length="255";
	property name="TemporaryPassword" ormtype="string" default="" length="255";
	property name="ChangePasswordOnLogin" ormtype="boolean" default="false";
	// The generic security questions are: favororite pet, favorite place, favorite childhood friend, and a random question. These are only used when requesting a forgotten password.
	property name="SecurityAnswer1" ormtype="string" default="" length="125";
	property name="SecurityAnswer2" ormtype="string" default="" length="125";
	property name="SecurityAnswer3" ormtype="string" default="" length="125";
	// The random security question allows the user to create a random key pair for extra security.
	property name="SecurityRandomQuestion" ormtype="string" default="" length="125";
	property name="SecurityRandomAnswer" ormtype="string" default="" length="35";
	property name="Salt" ormtype="string" default="" length="255";
	property name="LastLogin" ormtype="timestamp";
	property name="Active" ormtype="boolean" default="false";
	property name="Date" ormtype="timestamp";
}
