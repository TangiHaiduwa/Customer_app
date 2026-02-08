// lib/widgets/document_upload_card.dart
import 'package:flutter/material.dart';

class DocumentUploadCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final VoidCallback onUpload;
  final bool isUploaded;
  final VoidCallback? onRemove;
  final String? fileName;

  const DocumentUploadCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.onUpload,
    this.isUploaded = false,
    this.onRemove,
    this.fileName,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isUploaded ? null : onUpload,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isUploaded ? const Color(0xFFF0F9F4) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isUploaded ? const Color(0xFF0A5C36) : Colors.grey.shade300,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: isUploaded
                    ? const Color(0xFF0A5C36).withOpacity(0.1)
                    : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: isUploaded ? const Color(0xFF0A5C36) : Colors.grey.shade600,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: isUploaded
                          ? const Color(0xFF2D3748)
                          : Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 14,
                      color: isUploaded
                          ? Colors.grey.shade600
                          : Colors.grey.shade500,
                    ),
                  ),
                  if (fileName != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      fileName!,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (isUploaded && onRemove != null)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: onRemove,
              )
            else
              Icon(
                isUploaded
                    ? Icons.check_circle_rounded
                    : Icons.arrow_forward_ios_rounded,
                color: isUploaded ? const Color(0xFF0A5C36) : Colors.grey.shade400,
              ),
          ],
        ),
      ),
    );
  }
}