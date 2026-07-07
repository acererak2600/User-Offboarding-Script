# User-Offboarding-Script
Powershell script used to remove groups, set description to deletion date and move user to leavers OU for on-premises AD 

This script requires the powershell ActiveDirectory powershell module. 

Before using the script these variables need to be changed:
$OUAfter, $OUBefore, $LogFile, $userType

If using in a multi-domain forest you will need to include a ResourceContextServer variable or enter directly into the script where required. This has been removed from the default script for ease of use in smaller environments. 

The script takes admin credentials (must be global or domain admin) and stores them as a secure string to authenticate commands. Please ensure this meets your security posture or is adapted to meet your org security requirements. This may not be a requirement of your org and can be removed along with the credential flag seen in several functions. 

Please do not use this script on a production environment if you do not know what you are doing.

This script currently requires user interaction but could easily be modified to take flags to speed up the workflow. e.g. Powershell.exe User_Offboarding.ps1 -UserCSV C:/leavers.csv -Credentials C:/credentials.xml  
