component displayName="KendoTheme" persistent="true" table="KendoTheme" output="no" hint="ORM logic for the new Kendo Theme table" {

	property name="KendoThemeId" fieldtype="id" generator="native" setter="false";
	property name="KendoThemeName" ormtype="string" column="KendoTheme" length="50" default="";
	property name="KendoCommonCssFileLocation" ormtype="string" length="255" default="";
	property name="KendoThemeCssFileLocation" ormtype="string" length="255" default="";
	property name="KendoThemeMobileCssFileLocation" ormtype="string" length="255" default="text";
	property name="DarkTheme" ormtype="boolean" default="false";
	property name="Date" ormtype="timestamp";
}
