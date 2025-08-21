#!/bin/bash

# Function to print script usage
print_usage() {
    echo "Usage: bash organizer.sh [-s ext|date] [-d] [-e extension_list] [-l logfile] [-h] [-z] [-zx] <src_dir> <dest_dir>"
    echo "Options:"
    echo "  -s: Organization style. 'ext' for extension-based (default), 'date' for date-based."
    echo "  -d: Delete original files after organizing."
    echo "  -e: Exclude specified file extensions from organization."
    echo "  -l: Log file name to capture details of moved files."
    echo "  -h: Print this help message."
    echo "  -z: Extract the files to source directory."
    echo "  -x: Delete the zip files.(Compulsory to use -z with it)"
}

# Default values
organization_style="ext"
delete_files=false
excluded_extensions=""
log_file=""
extract=false
del_zip=false


# Parse command-line arguments
while getopts ':s:de:l:hzx' opt;do
    case ${opt} in
        s)
          organization_style=$OPTARG
	    ;;
        d)
          delete_files=true
            ;;
        e)
          excluded_extensions=$OPTARG
	    ;;
        l)
	  log_file=$OPTARG
            ;;
        h)
	  print_usage
            exit 0
            ;;
	z)
	    extract=true
	    ;;
        x)
 	    del_zip=true
	    ;;
	?)
            print_usage
            exit 1
            ;;
    esac
done

shift $(($OPTIND -1))
srcdir=$1
destdir=$2
i=0
if [[ "$extract" = "true" ]];then
	IFS=' '
	while read -r -d '' file;do
		extension="${file##*.}"
		if [[ "$extension" = "zip" ]];then
			mkdir -p "$srcdir/zipdump"
			unzip -o "$file" -d "$srcdir/zipdump"
			if [[ "$del_zip" = "true" ]];then
				rm "$file"
			fi
		fi
	done< <(find "$srcdir" -type f -print0)
fi
# Function to generate a unique file name by appending a number
generate_unique_filename() {
    local filename=$1
    local tp=$i
    local base="${filename%.*}"
    local extension="${filename##*.}"
    if [[ "$filename" = "$extension" ]];then        #if-else added because of files with no extension
    	echo "${base}_${tp}"
    else echo "${base}_${tp}.${extension}"
    fi
}

# Function to move file to destination folder
move_file() {
    local dest_folder=$2 #second command line argument to function is stored here

    # Check if a file with the same name already exists in the destination folder
     dest_file="${dest_folder}/$(basename $1)"
    while [ -e "$dest_file" ]; do
         i=$(($i+1))
	 src_file=$(generate_unique_filename "$(basename $1)")
         dest_file="${dest_folder}/$src_file"
    done

    # Move the file to the destination folder
    cp "$1" "$dest_file"
    # Log the details of the moved file
    if [ -n "$log_file" ]; then  #checks if the log_file is non-empty or not
        echo "$(date +"%Y-%m-%d %H:%M:%S"): $1 -> $dest_file" >> "$log_file"
    fi
}

# Function to organize files based on extension
organize_files_by_extension() {
    local src_dir=$1
    local dest_dir=$2
    # Iterate through the files in the source directory
    IFS=' '
    x=$(echo $excluded_extensions | cut -d "," -f 1- --output-delimiter=" ")    #echoing the excluded extensions separated by space
    while read -r -d '' file; do
	i=0
	g=true
	extension="${file##*.}"     #Get the file extension
	for j in $x;do
		if [[ "$extension" = "$j" ]];then              #checking that the extension matches any of the excluded extensions
			g=false
			break
		fi
	done
	if [[ "$extension" = "$file" ]];then              #Handling files with no extension
		mkdir -p "$dest_dir/no_extension"
		move_file "$file" "$dest_dir/no_extension"

       else if [[ "$g" = "true" ]];then
                 mkdir -p "$dest_dir/$extension"              #Create a folder for the file extension if it doesn't exist
		 move_file "$file" "$dest_dir/$extension"     #Move the file to the respective folder
       fi
       fi
    done < <(find "$src_dir" -type f -print0)
}

# Function to organize files based on creation date
organize_files_by_date() {
    local src_dir=$1
    local dest_dir=$2

    # Iterate through the files in the source directory
   IFS=' '
    while read -r -d '' file; do
        # Get the file creation date (day only)
        creation_date=$(stat -c %w "$file" | cut -d ' ' -f 1)

        # Create a folder for the creation date if it doesn't exist
        mkdir -p "$dest_dir/$creation_date"

        # Move the file to the respective folder
        move_file "$file" "$dest_dir/$creation_date"
    done < <(find "$src_dir" -type f -print0)
}

# Main script execution

# Check if source and destination directories are provided
if [ -z "$srcdir" ] || [ -z "$destdir" ]; then
    echo "Error: Source and destination directories are required."
    print_usage
    exit 1
fi

# Check if source directory exists
if [ ! -d "$srcdir" ]; then
    echo "Error: Source directory '$srcdir' does not exist."
    exit 1
fi

# Create the destination directory if it doesn't exist
mkdir -p "$destdir"

# Perform organization based on style
case "$organization_style" in
    "ext")
             organize_files_by_extension "$srcdir" "$destdir"
             ;;
   "date")
             organize_files_by_date "$srcdir" "$destdir"
             ;;
        *)
             echo "Error: Invalid organization style. Available options: 'ext' or 'date'."
             print_usage
             exit 1
             ;;
esac

# Delete original files if specified
if [[ "$delete_files" = "true" ]]; then
    u=true
    IFS=' '
    while read -r -d '' file; do
        # Check if the file extension is excluded from deletion
        extension="${file##*.}"
        for p in $x;do
		if [[ "$extension" = "$p" ]];then
			u=false
		fi
	done
	if [[ "$u" = "true" ]];then
		rm $file
	fi
    done< <(find "$srcdir" -type f -print0)
fi

# Print summary
folder_count=$(find "$destdir" -mindepth 1 -type d | wc -l)
file_count=$(find "$destdir" -type f | wc -l)
file_count_per_folder=$(find "$destdir" -mindepth 1 -type d -exec bash -c 'echo "$1" $(find "$1" -type f | wc -l)' _ {} \;)
echo "Summary:"
echo "Folder count : $folder_count"
echo "File count : $file_count"
echo "Files per folder :"
echo "$file_count_per_folder"
