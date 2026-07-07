<#
.SYNOPSIS
    Removes all AD group memberships (except Domain Users) and moves users to specified OU.
.DESCRIPTION
    Processes multiple users: logs groups, removes non-Domain Users groups, updates description,
    and moves to appropriate OU based on current location.
.NOTES
    WARNING: Removes all group memberships except Domain Users. Use with caution.
    Variables to set: $OUAfter, $OUBefore, $LogFile (in Main), $userType (in Move-ToLeaversOU function)
#>

#region --- Globals ---
$OUAfter = "AFTER_OU_PATH"
$OUBefore = "BEFORE_OU_PATH"
$LogFile = "YOURLOGFILE"

#region --- Functions ---
function Get-ValidUsername {
    param([int]$UserNumber, [int]$TotalUsers)
    do {
        $UserName = Read-Host "Enter username ($UserNumber of $TotalUsers) (or 'exit' to quit)"
        if ($UserName -eq 'exit') { exit }
        $user = Get-ADUser -Filter "SamAccountName -eq '$UserName'" -ErrorAction SilentlyContinue
        if (-not $user) { Write-Host "User '$UserName' not found. Try again." -ForegroundColor Red }
    } until ($user)
    return $user
}

function Remove-NonDomainUserGroups {
    param($User, $LogFile)
    
    # Get ALL groups (including nested memberships)
    $allGroups = Get-ADPrincipalGroupMembership -Identity $User | Select-Object DistinguishedName
    $domainUsersDN = (Get-ADGroup -Credential $Credential "Domain Users").DistinguishedName
    $groupsToRemove = $allGroups.DistinguishedName | Where-Object { $_ -ne $domainUsersDN }

    if (-not $groupsToRemove) {
        Write-Host "No groups to remove (only in Domain Users)." -ForegroundColor Yellow
        return
    }

    # Log groups
    $logContent = @(
        "======================================",
        "ALL group memberships for: $($User.SamAccountName)",
        "Date: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
        "======================================",
        $allGroups.DistinguishedName,
        ""
    )
    $logContent | Out-File $LogFile -Append -Encoding utf8

    # Remove groups
    $groupsToRemove | ForEach-Object {
        $groupName = (Get-ADGroup -Credential $Credential $_).Name
        try {
            Remove-ADGroupMember -Credential $Credential -Identity $_ -Members $User.DistinguishedName -Confirm:$false
            Write-Host "Removed from: $groupName" -ForegroundColor Green
        } catch {
            Write-Host "Failed to remove from ${groupName}: $_" -ForegroundColor Yellow
        }
    }
}

function Set-UserDeletionDate {
    param($User)
    try {
        $deleteDate = (Get-Date).AddYears(1).ToString("dd/MM/yyyy")
        Set-ADUser -Credential $Credential $User -Description "Delete Date - $deleteDate"
        Write-Host "Description updated with deletion date: $deleteDate"
    } catch {
        Write-Host "Description update failed: $_" -ForegroundColor Red
    }
}

function Move-ToLeaversOU {
    param($User)
    
    Write-Host "Current user location: $($User.DistinguishedName)" -ForegroundColor Yellow
    
    # Simple logic based on OU structure
    if ($User.DistinguishedName -like $OUBefore) {
        $leaversPath = $OUAfter
        $userType = "CHANGEME" 
    }
    #This can be duplicated to handle multiple OUs if needed
    else {
        Write-Host "Cannot determine Leavers OU - user not in OU structure" -ForegroundColor Red
        return
    }
    
    Write-Host "Identified as: $userType" -ForegroundColor Cyan
    
    $answer = (Read-Host "Move to $userType Leavers OU? (Y/N)").ToLower()
    if ($answer -eq 'y') {
        try {
            Move-ADObject -Credential $Credential -Identity $User.DistinguishedName -TargetPath $leaversPath
            Write-Host "SUCCESS: Moved to $userType Leavers OU" -ForegroundColor Green
        }
        catch {
            Write-Host "ERROR: Failed to move user - $_" -ForegroundColor Red
        }
    } else {
        Write-Host "Move cancelled." -ForegroundColor Yellow
    }
}

function Start-User {
    param($User, $UserNumber, $TotalUsers)
    
    $UserLogFile = "$LogFile\$($User.SamAccountName).log"
    
    if ($UserNumber) {
        Write-Host "`nProcessing user $UserNumber of $TotalUsers : $($User.SamAccountName)" -ForegroundColor Cyan
    }
            
    Remove-NonDomainUserGroups -User $User -LogFile $UserLogFile
    Set-UserDeletionDate -User $User
    Move-ToLeaversOU -User $User
    
    Write-Host "User $($User.SamAccountName) processed successfully.`n" -ForegroundColor Cyan
}

#endregion --- Functions ---

#region --- Main Script ---
# Import AD module
if (-not (Get-Module ActiveDirectory)) { 
    Import-Module ActiveDirectory -ErrorAction Stop 
}

#Stores admin credentials for the session in secureString format. This is used for all AD cmdlets that require elevated privileges.
$Credential = Get-Credential -Message "Admin access required - Please enter your admin credentials."
Write-host "USER OFFBOARDING TOOL - LOG & REMOVE GROUP MEMBERSHIP, DISABLE, RENAME, MOVE TO LEAVERS OU" -ForegroundColor Cyan

$inputMethod = Read-Host "Input method: (1) Manual entry or (2) CSV file [Enter 1 or 2]"

if ($inputMethod -eq "2") {
    # CSV input method
    $csvPath = Read-Host "Enter path to CSV file: "
    try {
        $users = Import-Csv $csvPath
        $userObjects = @()
        
        foreach ($user in $users) {
            # Assuming CSV has a 'Username' column - adjust if needed
            $username = $user.Username
            if (-not $username) { 
                Write-Host "CSV missing 'Username' column or value" -ForegroundColor Red
                continue
            }
            
            $adUser = Get-ADUser -Filter "SamAccountName -eq '$username'" -ErrorAction SilentlyContinue
            if ($adUser) {
                $userObjects += $adUser
                Write-Host "Found user: $username" -ForegroundColor Green
            } else {
                Write-Host "User '$username' not found in AD" -ForegroundColor Red
            }
        }
        
        if ($userObjects.Count -eq 0) {
            Write-Host "No valid users found in CSV" -ForegroundColor Red
            exit
        }
        
        $count = $userObjects.Count
        Write-Host "Processing $count users from CSV..." -ForegroundColor Cyan
    }
    catch {
        Write-Host "Error reading CSV: $_" -ForegroundColor Red
        exit
    }
} else {
    # Original manual input method
    # Get user count with validation
    do {
        try {
            $count = [int](Read-Host "How many users to process?")
            if ($count -le 0) { throw "Must be positive" }
            break
        } catch {
            Write-Host "Invalid number. Please enter a positive integer." -ForegroundColor Red
        }
    } while ($true)
}


# Process each user
if ($inputMethod -eq "2") {
    # Process users from CSV
    for ($i = 0; $i -lt $userObjects.Count; $i++) {
        try {
            $User = $userObjects[$i]
            $userNumber = $i + 1
            Start-User -User $User -UserNumber $userNumber -TotalUsers $count
        } catch {
            Write-Host "Fatal error processing user: $_" -ForegroundColor Red
        }
    }
} else {
    # Original processing for manual input
    1..$count | ForEach-Object {
        $userNumber = $_
        try {
            $User = Get-ValidUsername -UserNumber $userNumber -TotalUsers $count            
            Start-User -User $User -UserNumber $userNumber -TotalUsers $count
        } catch {
            Write-Host "Fatal error processing user: $_" -ForegroundColor Red
        }
    }
}
#endregion --- Main Script ---
