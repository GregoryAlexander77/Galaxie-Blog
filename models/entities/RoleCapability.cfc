component displayName="RoleCapability" persistent="true" table="RoleCapability" output="no" hint="ORM logic for the new RoleCapability table. This table will map out the capabilities for each role." {

	property name="RoleCapabilityId" fieldtype="id" generator="native" setter="false";
	// Many capabilities for each blog.
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	// Many capabilities for each role.
	property name="RoleRef" ormtype="int" fieldtype="many-to-one" cfc="Role" fkcolumn="RoleRef" cascade="all";
	property name="CapabilityRef" ormtype="int" fieldtype="many-to-one" cfc="Capability" fkcolumn="CapabilityRef" cascade="all";
	property name="Date" ormtype="timestamp";
}
