component displayName="WebFormPost" persistent="true" table="WebFormPost" output="no" hint="A post or page that shows a form, its sign-up list or both below its text (2026-10-13), chosen under 'Show on' in the form editor. What shows is the form's ShowOnMode. Managed by models/WebForms.cfc." {

	property name="WebFormPostId" fieldtype="id" generator="native" setter="false";
	// Plain numbers, not ORM relationships (as in WebForm.cfc): deleting a form or a post must never cascade to the other.
	property name="WebFormRef" ormtype="int" default="0";
	property name="PostRef" ormtype="int" default="0";
	property name="Date" ormtype="timestamp";
}
