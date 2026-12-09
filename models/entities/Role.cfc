component displayName="Role" persistent="true" table="Role" output="no" hint="ORM logic for the new UserRole table. This Provides the role of the logged in user." {

	property name="RoleId" fieldtype="id" generator="native" setter="false";
	// Many roles for each blog.
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	// A psuedo column to extract the capabilities for each role.
	property name="RoleCapability" singularname="RoleCapability" ormtype="int" fieldtype="one-to-many" cfc="RoleCapability" fkcolumn="RoleRef" cascade="all" inverse="true" missingRowIgnored="true";
	property name="RoleUuid" ormtype="string" default="" length="35";
	property name="RoleName" ormtype="string" default="" length="50";
	property name="Description" ormtype="string" default="" length="125";
	property name="Date" ormtype="timestamp";
}
