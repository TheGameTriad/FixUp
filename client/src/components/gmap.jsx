"use client";

import { useEffect, useState } from "react";
import { AlertCircle } from 'lucide-react';
import { Alert, AlertDescription } from "@/components/ui/alert";

export function Gmap({ region = "Islamabad" }) {
  const [isLoading, setIsLoading] = useState(true);
  const [hasError, setHasError] = useState(false);

  const googleMapsApiKey = process.env.NEXT_PUBLIC_GOOGLE_MAPS_API_KEY;
  const embedUrl = `https://www.google.com/maps/embed/v1/place?key=${googleMapsApiKey}&q=${encodeURIComponent(region)},Pakistan`;

  const handleIframeLoad = () => {
    setIsLoading(false);
  };

  const handleIframeError = () => {
    setIsLoading(false);
    setHasError(true);
  };

  // The map is optional: without a key, job posting works as usual.
  if (!googleMapsApiKey) {
    return (
      <p className="text-sm text-muted-foreground">
        Map preview is off. Set NEXT_PUBLIC_GOOGLE_MAPS_API_KEY to show it.
      </p>
    );
  }

  return (
    <div className="w-full">
      {hasError ? (
        <Alert variant="destructive">
          <AlertCircle className="h-4 w-4" />
          <AlertDescription>
            Unable to load map for {region}. Please check your internet connection or API key.
          </AlertDescription>
        </Alert>
      ) : (
        <div className="relative w-full rounded-xl overflow-hidden border border-border shadow-sm">
          {isLoading && (
            <div className="absolute inset-0 bg-muted animate-pulse z-10" />
          )}
          <iframe
            src={embedUrl}
            width="100%"
            height="400"
            style={{
              border: "none",
              minWidth: "300px",
              minHeight: "200px",
            }}
            allowFullScreen
            loading="lazy"
            referrerPolicy="no-referrer-when-downgrade"
            onLoad={handleIframeLoad}
            onError={handleIframeError}
            title={`Map of ${region}, Pakistan`}
          />
        </div>
      )}
    </div>
  );
}
