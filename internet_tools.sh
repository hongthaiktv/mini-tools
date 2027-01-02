#!/data/data/com.termux/files/usr/bin/bash

lineSpacer="                                                        "
lineSeparator=" ------------------------------------------------------ "

menu.internet_tools() {
	clear
	local menu_title='INTERNET TOOLS'
	printf "\033[44m $menu_title \033[0m\n\033[44m ${lineSeparator:1:${#menu_title}} \033[0m\n\n"
	tmenu "1. Save Certificate" "2. Upload to MSpreader" "3. Message to MSpreader"
}

randomNumber() {
	local number
	while :; do
		number=$(date "+%${1}N" | sed -E s/^0+//)
		if [[ -n $number && $number -ge 1 ]]; then
			break
		fi
	done
	echo -n $number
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

internet_tools.encryptMessage() {
	encryptedMessage=''
	local cert message="$1"
	local dotOpt=$(shopt -p dotglob)
	dotOpt=${dotOpt:7:1}
	if [[ "$dotOpt" == "u" ]]; then
		shopt -s dotglob
	fi

	local certs=()
	for file in "$HOME/.tfe/certs/"*; do
		if [[ -f "$file" && ( "$file" == *.crt || "$file" == *.pem ) ]]; then
			certs+=( "$(basename "$file")" )
		fi
	done

	if [[ ${#certs[@]} -gt 0 ]]; then
		local title="\033[44m Select Recipient Certificate \033[0m\n\033[44m ---------------------------- \033[0m\n\n"
		printf "$title"
		tmenu "${certs[@]}"

		if [[ "$TMENU_RESULT" == "$ESC_KEY" ]]; then
			read -rep "select | (c)ancel | path: (select) " cert
			echo
			eval cert="$cert"
			if [[ -z "$cert" ]]; then
				tmenu.fileExplorer "slFile"
				cert="$TMENU_RESULT"
			fi
			if [[ "$cert" == "$ESC_KEY" || "$cert" == 'c' || "$cert" == 'C' || "$cert" == 'EXIT' ]]; then
				return 1
			else
				encryptedMessage="$(echo -en "$message" | openssl cms -encrypt -outform der -aes-256-gcm "$cert" | openssl base64 -A)"
				if [[ $? -ne 0 ]]; then
					echo
					read -rsn1 -p "Press any key to continue..." key
				fi
			fi
		elif [[ "$TMENU_RESULT" != 'EXIT' ]]; then
			for (( i=0 ; i<${#certs[@]} ; i++ )); do
				if [[ "$TMENU_RESULT" == "${certs[$i]}" ]]; then
					cert="$TMENU_RESULT"
					encryptedMessage="$(echo -en "$message" | openssl cms -encrypt -outform der -aes-256-gcm "$HOME/.tfe/certs/$cert" | openssl base64 -A)"
					if [[ $? -ne 0 ]]; then
						echo
						read -rsn1 -p "Press any key to continue..." key
					fi
					break
				fi
			done
		fi
	else
		echo "Don't have any certificate to encrypt."
		printf "Please add certificate to \033[1;36m$HOME/.tfe/certs\033[0m\n"
		echo
		read -rep "select | (c)ancel | path: (select) " cert
		echo
		eval cert="$cert"
		if [[ -z "$cert" ]]; then
			tmenu.fileExplorer "slFile"
			cert="$TMENU_RESULT"
		fi
		if [[ "$cert" != "$ESC_KEY" && "$cert" != 'c' && "$cert" != 'C' && "$cert" != 'EXIT' ]]; then
			encryptedMessage="$(echo -en "$message" | openssl cms -encrypt -outform der -aes-256-gcm "$cert" | openssl base64 -A)"
			if [[ $? -ne 0 ]]; then
				echo
				read -rsn1 -p "Press any key to continue..." key
			fi
		fi
	fi

	if [[ "$dotOpt" == "u" ]]; then
		shopt -u dotglob
	fi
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

	local url file message integrity spreader="curl" isSecret
	if [[ ${#urls[@]} -eq 0 ]]; then
		read -rep "Address: " url
		isSecret="${url:0:1}"
		if [[ "$isSecret" == '!' ]]; then
			url="${url:1}"
		fi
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
			if [[ "$isSecret" != '!' ]]; then
				echo "$url" >> "$HOME/.tfe/mspreader"
			fi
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
			isSecret="${url:0:1}"
			if [[ "$isSecret" == '!' ]]; then
				url="${url:1}"
			fi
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
				if [[ "$isSecret" != '!' ]]; then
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

internet_tools.messageToMSpreader() {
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

	local url message integrity json spreader="curl" isSecret isEncrypt
	if [[ ${#urls[@]} -eq 0 ]]; then
		read -rep "Address: " url
		isSecret="${url:0:1}"
		if [[ "$isSecret" == '!' ]]; then
			url="${url:1}"
		fi
		read -rep "Message: (cancel) " message
		if [[ -z "$message" ]]; then
			return 1
		fi
		if [[ "${message:0:1}" == '$' ]]; then
			eval message="$message"
		else
			eval message='$message'
		fi
		read -rn1 -p "Encrypt? (y/N) " isEncrypt
		if [[ -n "$isEncrypt" ]]; then
			echo
		fi
		if [[ "$isEncrypt" == 'y' || "$isEncrypt" == 'Y' ]]; then
			local randNum isDummy
			read -rn1 -p "Insert dummy? (Y/n/1-5) " isDummy
			if [[ -n "$isDummy" ]]; then
				echo
			fi
			echo
			if [[ -z "$isDummy" || "$isDummy" == 'y' || "$isDummy" == 'Y' ]]; then
				randNum=$(randomNumber 3)
				message="$(openssl rand -hex $randNum) $message"
			elif [[ "$isDummy" =~ [1-9] ]]; then
				if [[ $isDummy -gt 5 ]]; then
					printf '\033[1;31mDummy size too large.\033[0m\n'
					echo
					read -rsn1 -p "Press any key to continue..." key
					return 1
				fi
				randNum=$(randomNumber $isDummy)
				message="$(openssl rand -hex $randNum) $message"
			fi
			internet_tools.encryptMessage "$message"
			message="$encryptedMessage"
			if [[ -z "$message" ]]; then
				return 1
			fi
		fi
		echo
		json=$'{\n\t"message": "'"$message"$'",\n\t"slogan": "In God We Trust",\n\t"location": {\n\t\t"name": "Vatican City",\n\t\t"coordinate": "41.902187,12.453938",\n\t\t"plusCode": "8FHJWF23+VH"\n\t}\n}'
		integrity="$(echo -en "$json" | sha1sum | grep -Eo "^[^ ]+")"
		json=$'{\n\t"data": {\n\t\t"message": "'"$message"$'",\n\t\t"slogan": "In God We Trust",\n\t\t"location": {\n\t\t\t"name": "Vatican City",\n\t\t\t"coordinate": "41.902187,12.453938",\n\t\t\t"plusCode": "8FHJWF23+VH"\n\t\t}\n\t},\n\t"spreader": "'"$spreader"$'"\n}'
		printf "$json" | curl --json @- "$url?integrity=$integrity"
		if [[ $? -eq 0 ]]; then
			if [[ "$isSecret" != '!' ]]; then
				echo "$url" >> "$HOME/.tfe/mspreader"
			fi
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
			isSecret="${url:0:1}"
			if [[ "$isSecret" == '!' ]]; then
				url="${url:1}"
			fi
			read -rep "Message: (cancel) " message
			if [[ -z "$message" ]]; then
				return 1
			fi
			if [[ "${message:0:1}" == '$' ]]; then
				eval message="$message"
			else
				eval message='$message'
			fi
			read -rn1 -p "Encrypt? (y/N) " isEncrypt
			if [[ -n "$isEncrypt" ]]; then
				echo
			fi
			if [[ "$isEncrypt" == 'y' || "$isEncrypt" == 'Y' ]]; then
				local randNum isDummy
				read -rn1 -p "Insert dummy? (Y/n/1-5) " isDummy
				if [[ -n "$isDummy" ]]; then
					echo
				fi
				echo
				if [[ -z "$isDummy" || "$isDummy" == 'y' || "$isDummy" == 'Y' ]]; then
					randNum=$(randomNumber 3)
					message="$(openssl rand -hex $randNum) $message"
				elif [[ "$isDummy" =~ [1-9] ]]; then
					if [[ $isDummy -gt 5 ]]; then
						printf '\033[1;31mDummy size too large.\033[0m\n'
						echo
						read -rsn1 -p "Press any key to continue..." key
						return 1
					fi
					randNum=$(randomNumber $isDummy)
					message="$(openssl rand -hex $randNum) $message"
				fi
				internet_tools.encryptMessage "$message"
				message="$encryptedMessage"
				if [[ -z "$message" ]]; then
					return 1
				fi
			fi
			echo
			json=$'{\n\t"message": "'"$message"$'",\n\t"slogan": "In God We Trust",\n\t"location": {\n\t\t"name": "Vatican City",\n\t\t"coordinate": "41.902187,12.453938",\n\t\t"plusCode": "8FHJWF23+VH"\n\t}\n}'
			integrity="$(echo -en "$json" | sha1sum | grep -Eo "^[^ ]+")"
			json=$'{\n\t"data": {\n\t\t"message": "'"$message"$'",\n\t\t"slogan": "In God We Trust",\n\t\t"location": {\n\t\t\t"name": "Vatican City",\n\t\t\t"coordinate": "41.902187,12.453938",\n\t\t\t"plusCode": "8FHJWF23+VH"\n\t\t}\n\t},\n\t"spreader": "'"$spreader"$'"\n}'
			printf "$json" | curl --json @- "$url?integrity=$integrity"
			if [[ $? -eq 0 ]]; then
				if [[ "$isSecret" != '!' ]]; then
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
			fi
			echo
			echo
			read -rsn1 -p "Press any key to continue..." key
		elif [[ "$TMENU_RESULT" != 'EXIT' && "$TMENU_RESULT" != 'MAINMENU' ]]; then
			for (( i=0 ; i<${#urls[@]} ; i++ )); do
				if [[ "$TMENU_RESULT" == "${urls[$i]}" ]]; then
					url="$TMENU_RESULT"
					read -rep "Message: (cancel) " message
					if [[ -z "$message" ]]; then
						return 1
					fi
					if [[ "${message:0:1}" == '$' ]]; then
						eval message="$message"
					else
						eval message='$message'
					fi
					read -rn1 -p "Encrypt? (y/N) " isEncrypt
					if [[ -n "$isEncrypt" ]]; then
						echo
					fi
					if [[ "$isEncrypt" == 'y' || "$isEncrypt" == 'Y' ]]; then
						local randNum isDummy
						read -rn1 -p "Insert dummy? (Y/n/1-5) " isDummy
						if [[ -n "$isDummy" ]]; then
							echo
						fi
						echo
						if [[ -z "$isDummy" || "$isDummy" == 'y' || "$isDummy" == 'Y' ]]; then
							randNum=$(randomNumber 3)
							message="$(openssl rand -hex $randNum) $message"
						elif [[ "$isDummy" =~ [1-9] ]]; then
							if [[ $isDummy -gt 5 ]]; then
								printf '\033[1;31mDummy size too large.\033[0m\n'
								echo
								read -rsn1 -p "Press any key to continue..." key
								return 1
							fi
							randNum=$(randomNumber $isDummy)
							message="$(openssl rand -hex $randNum) $message"
						fi
						internet_tools.encryptMessage "$message"
						message="$encryptedMessage"
						if [[ -z "$message" ]]; then
							return 1
						fi
					fi
					echo
					json=$'{\n\t"message": "'"$message"$'",\n\t"slogan": "In God We Trust",\n\t"location": {\n\t\t"name": "Vatican City",\n\t\t"coordinate": "41.902187,12.453938",\n\t\t"plusCode": "8FHJWF23+VH"\n\t}\n}'
					integrity="$(echo -en "$json" | sha1sum | grep -Eo "^[^ ]+")"
					json=$'{\n\t"data": {\n\t\t"message": "'"$message"$'",\n\t\t"slogan": "In God We Trust",\n\t\t"location": {\n\t\t\t"name": "Vatican City",\n\t\t\t"coordinate": "41.902187,12.453938",\n\t\t\t"plusCode": "8FHJWF23+VH"\n\t\t}\n\t},\n\t"spreader": "'"$spreader"$'"\n}'
					printf "$json" | curl --json @- "$url?integrity=$integrity"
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
			"1. Save Certificate") internet_tools.save_certificate ;;
			"2. Upload to MSpreader") internet_tools.uploadToMSpreader ;;
			"3. Message to MSpreader") internet_tools.messageToMSpreader ;;
			"$ESC_KEY") break ;;
		esac
	done
}

