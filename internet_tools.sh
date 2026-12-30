#!/data/data/com.termux/files/usr/bin/bash

lineSpacer="                                                        "
lineSeparator=" ------------------------------------------------------ "

menu.internet_tools() {
	clear
	local menu_title='INTERNET TOOLS'
	printf "\033[44m $menu_title \033[0m\n\033[44m ${lineSeparator:1:${#menu_title}} \033[0m\n\n"
	tmenu "1. Save Certificate" "2. Upload to MSpreader"
}

internet_tools.save_certificate() {
	local url
	local action
	local certsDir='.'
	read -rep "https://" url
	read -rn1 -p "Save | All | View | Cancel? (S/a/v/c) " action
	if [[ -z "$action" || "$action" == 's' || "$action" == 'S' || "$action" == 'a' || "$action" == 'A' ]]; then
		if [[ -n "$action" ]]; then
			echo
		fi
		local msg='Save certificate to'
		if [[ "$action" == 'a' || "$action" == 'A' ]]; then
			msg='Save all certificates chain to'
		fi
		read -rn1 -p "$msg "$'\033[1;36m'"~/.tfe/certs"$'\033[0m? (Y/n) ' saveToCerts
		if [[ -n "$saveToCerts" ]]; then
			echo
		fi
	fi
	echo
	if [[ -z "$saveToCerts" || "$saveToCerts" == 'y' || "$saveToCerts" == 'Y' ]]; then
		certsDir="$HOME/.tfe/certs"
	fi
	if [[ -z "$action" || "$action" == 's' || "$action" == 'S' ]]; then
		echo | openssl s_client -4 -connect "$url:443" | openssl x509 -out "$certsDir/$url.crt"
	elif [[ "$action" == 'a' || "$action" == 'A' ]]; then
		echo | openssl s_client -4 -showcerts -connect "$url:443" | sed -n "/-----BEGIN CERTIFICATE-----/,/-----END CERTIFICATE-----/p" > "$certsDir/$url.pem"
	elif [[ "$action" == 'v' || "$action" == 'V' ]]; then
		local version="$(openssl version)"
		version=${version:8:1}
		local multi=''
		if [[ $version -ge 4 ]]; then
			multi='-multi'
		fi
		local certInfo="$(echo | openssl s_client -4 -showcerts -connect "$url:443" | openssl x509 -subject -issuer -dates -serial -fingerprint -sha256 -email -noout "$multi" | sed -E "s/(^subject.*$)/\n\\\033[1;36m\1\\\033[0m/")"
		printf "$certInfo\n"
	else return
	fi
	echo
	read -rsn1 -p "Press any key to continue..." key
}

internet_tools.uploadToMSpreader() {
	if [[ ! -f "$HOME/.tfe/mspreader" && ! -h "$HOME/.tfe/mspreader" ]]; then
		if [[ -e "$HOME/.tfe/mspreader" ]]; then
			printf "Can't create \033[1;31m~/.tfe/mspreader\033[0m. File exist!\n"
			echo
			ls -ld "$HOME/.tfe/mspreader"
			echo
			read -rsn1 -p "Press any key to continue..." key
			return 1
		fi
		touch "$HOME/.tfe/mspreader"
	fi

	local prevIFS="$IFS"
	IFS=$'\n'
	local urls=( $(cat "$HOME/.tfe/mspreader") )
	IFS="$prevIFS"

	local url file message integrity spreader="curl"
	if [[ ${#urls[@]} -eq 0 ]]; then
		read -rep "Address: " url
		read -rep "File: (select) " file
		eval file="$file"
		if [[ -z "$file" ]]; then
			tmenu.fileExplorer "slFile"
			file="$TMENU_RESULT"
			if [[ "$file" == "$ESC_KEY" || "$file" == 'EXIT' ]]; then
				return 1
			fi
		fi
		read -rep "Message: " message
		echo
		integrity="$(sha1sum "$file" | grep -Eo "^[^ ]+")"
		curl -F "files=@$file" -F "message=$message" -F "spreader=$spreader" "$url?integrity=$integrity"
		if [[ $? -eq 0 ]]; then
			echo "$url" >> "$HOME/.tfe/mspreader"
		fi
		echo
		echo
		read -rsn1 -p "Press any key to continue..." key
	else
		local menu_title='Select Address'
		printf "\033[44m $menu_title \033[0m\n\033[44m ${lineSeparator:1:${#menu_title}} \033[0m\n\n"
		tmenu "${urls[@]}"
		if [[ "$TMENU_RESULT" == "$ESC_KEY" ]]; then
			read -rep "Address: " url
			read -rep "File: (select) " file
			eval file="$file"
			if [[ -z "$file" ]]; then
				tmenu.fileExplorer "slFile"
				file="$TMENU_RESULT"
				if [[ "$file" == "$ESC_KEY" || "$file" == 'EXIT' ]]; then
					return 1
				fi
			fi
			read -rep "Message: " message
			echo
			integrity="$(sha1sum "$file" | grep -Eo "^[^ ]+")"
			curl -F "files=@$file" -F "message=$message" -F "spreader=$spreader" "$url?integrity=$integrity"
			if [[ $? -eq 0 ]]; then
				local exist=0
				for (( i=0 ; i<${#urls[@]} ; i++ )); do
					if [[ "$url" == "${urls[$i]}" ]]; then
						exist=1
						break
					fi
				done
				if [[ $exist -eq 0 ]]; then
					echo "$url" >> "$HOME/.tfe/mspreader"
				fi
			fi
			echo
			echo
			read -rsn1 -p "Press any key to continue..." key
		elif [[ "$TMENU_RESULT" != 'EXIT' && "$TMENU_RESULT" != 'MAINMENU' ]]; then
			for (( i=0 ; i<${#urls[@]} ; i++ )); do
				if [[ "$TMENU_RESULT" == "${urls[$i]}" ]]; then
					url="$TMENU_RESULT"
					read -rep "File: (select) " file
					eval file="$file"
					if [[ -z "$file" ]]; then
						tmenu.fileExplorer "slFile"
						file="$TMENU_RESULT"
						if [[ "$file" == "$ESC_KEY" || "$file" == 'EXIT' ]]; then
							return 1
						fi
					fi
					read -rep "Message: " message
					echo
					integrity="$(sha1sum "$file" | grep -Eo "^[^ ]+")"
					curl -F "files=@$file" -F "message=$message" -F "spreader=$spreader" "$url?integrity=$integrity"
					echo
					echo
					read -rsn1 -p "Press any key to continue..." key
					break
				fi
			done
		fi
	fi
}

internet_tools.show() {
	until [[ "$TMENU_RESULT" == 'EXIT' || "$TMENU_RESULT" == 'MAINMENU' ]]; do
		menu.internet_tools
		case "$TMENU_RESULT" in
			"1. Save Certificate")
				internet_tools.save_certificate
				;;

			"2. Upload to MSpreader")
				internet_tools.uploadToMSpreader
				;;

			"$ESC_KEY")
				break
				;;
		esac
	done
}

