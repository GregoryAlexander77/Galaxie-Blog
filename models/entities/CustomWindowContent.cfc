component displayName="CustomWindowContent" persistent="true" table="CustomWindowContent" output="no" hint="ORM logic for the new Custom Window Content table, used to provide custom content in a new Kendo window." {

	property name="CustomWindowContentId" fieldtype="id" generator="native" setter="false";
	// Many windows for one blog
	property name="BlogRef" ormtype="int" fieldtype="many-to-one" cfc="Blog" fkcolumn="BlogRef" cascade="all";
	// A PostId is not required. This is only a place holder to get the the post and there is no ORM relationship here.
	property name="PostRef" ormtype="int" default="0";
	property name="CustomWindowShortDesc" ormtype="string" length="75" default="" hint="This is used for the user to select the appropriate window if they want to edit an existing custom window. We will not know the ID in the TinyMce post editor as the button is created automatically";
	property name="ButtonName" ormtype="string" length="75" default="";
	property name="ButtonLabel" ormtype="string" length="125" default="";
	property name="ButtonOptArgs" ormtype="string" length="225" default="";
	property name="WindowName" ormtype="string" length="75" default="";
	property name="WindowTitle" ormtype="string" length="125" default="";
	property name="WindowHeight" ormtype="string" length="15" default="";
	property name="WindowWidth" ormtype="string" length="15" default="";
	// The content is either an include or content.
	property name="CfincludePath" ormtype="string" length="225" default="";
	property name="Content" ormtype="string" sqltype="nvarchar(max)" default="";
	property name="Active" ormtype="boolean" default="true";
	property name="Date" ormtype="timestamp";
}
