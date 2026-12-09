component displayName="ContentTemplateType" persistent="true" table="ContentTemplateType" output="no" hint="ORM logic for the new ContentTemplateType table." {

	property name="ContentTemplateTypeId" fieldtype="id" generator="native" setter="false";
	property name="ContentTemplateType" ormtype="string" default="" length="255";
	property name="ContentTemplateTypeDesc" ormtype="string" default="" length="1200";
	property name="Date" ormtype="timestamp";
}
