component displayName="Capability" persistent="true" table="Capability" output="no" hint="ORM logic for the new Capability table. A given role has many capabilities" {

	property name="CapabilityId" fieldtype="id" generator="native" setter="false";
	// Note: the role capability relationship should already be defined and the relationship is between RoleCapability.CapabilityRef and Capability.CapabilityId
	property name="CapabilityUuid" ormtype="string" default="" length="50";
	property name="CapabilityName" ormtype="string" default="" length="50";
	property name="CapabilityUiLabel" ormtype="string" default="" length="75";
	property name="CapabilityDescription" ormtype="string" default="" length="125";
	property name="Date" ormtype="timestamp";
}
