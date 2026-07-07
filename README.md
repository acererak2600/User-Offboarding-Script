# User-Offboarding-Script
PowerShell script used to remove groups, set the description to the deletion date, and move the user to the Leavers OU for on-premises AD.

This script requires the PowerShell ActiveDirectory module.


Before using the script, these variables need to be changed: $OUAfter, $OUBefore, $LogFile, $userType.

If using this in a multi-domain forest, you will need to include a ResourceContextServer variable, or enter it directly into the script where required. This has been removed from the default script for ease of use in smaller environments.

The script takes admin credentials (must be Global or Domain Admin) and stores them as a secure string to authenticate commands. Please ensure this meets your security posture or is adapted to meet your organization's security requirements. This may not be a requirement for your organization and can be removed, along with the credential flag seen in several functions.

Please do not use this script in a production environment if you do not know what you are doing.

This script currently requires user interaction but could easily be modified to accept flags to speed up the workflow, e.g., Powershell.exe User_Offboarding.ps1 -UserCSV C:/leavers.csv -Credentials C:/credentials.xml
