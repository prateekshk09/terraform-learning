provider "aws" {
  region = "ap-south-1"
}

resource "aws_s3_bucket" "first" {
  bucket = "prateek-first-bucket"
}

output "bucket_name" {
  value = aws_s3_bucket.first.bucket
}
