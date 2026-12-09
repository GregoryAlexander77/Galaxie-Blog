component displayName="ContentTemplateContentZone" persistent="true" table="ContentTemplateContentZone" output="no" hint="ORM logic for the new ContentTemplateContentZone table. This is a link table" {

	property name="ContentTemplateContentZoneId" fieldtype="id" generator="native" setter="false";
	// There can be many templates and zones
	property name="ContentTemplateRef" ormtype="int" fieldtype="many-to-one" cfc="ContentTemplate" fkcolumn="ContentTemplateRef" cascade="all";
	property name="ContentZoneRef" ormtype="int" fieldtype="many-to-one" cfc="ContentZone" fkcolumn="ContentZoneRef" cascade="all";
	property name="Date" ormtype="timestamp";
}
