/*
	2026-11-21: converted from tags to script (no change in what it does).
*/
component displayname="HtmlUtils" hint="HTML utilities" name="HtmlUtils" {

	// Used to create alternating roles in HTML tables
	public string function getKendoClass(required any previousKendoClass hint="What was the previous Kendo class or the prior row?") output="false" hint="Switches the Kendo class for the creation of alternating table rows" {

		// If the previous class is empty, the kendo class is k-content
		if (previousKendoClass eq '' or previousKendoClass eq 'k-alt') {
			kendoClass = 'k-content';
		} else {
			kendoClass = 'k-alt';
		}

		return kendoClass;

	}

	// String formatting
	public string function compressCode(required any str) output="false" {
		// Remove empty lines
		formattedStr = reReplace( arguments.str, "[\r\n]\s*([\r\n]|\Z)", "#chr(13)##chr(10)#", "all" );
		// Remove spaces
		formattedStr = reReplace( formattedStr, "[\s]+"," ", "all" );
		return formattedStr;
	}


}