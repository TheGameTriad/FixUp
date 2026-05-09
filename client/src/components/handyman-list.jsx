"use client";

import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { useState, useEffect } from "react";
import { MapPin, Star, Briefcase } from 'lucide-react';

export function HandymanList({ handymen = [], profession, area }) {
  const [searchTerm, setSearchTerm] = useState("");
  const [filtered, setFiltered] = useState(handymen);

  useEffect(() => {
    if (searchTerm.trim() === "") {
      setFiltered(handymen);
    } else {
      const searched = handymen.filter(
        (hm) =>
          hm.firstName?.toLowerCase().includes(searchTerm.toLowerCase()) ||
          hm.lastName?.toLowerCase().includes(searchTerm.toLowerCase()) ||
          hm.bio?.toLowerCase().includes(searchTerm.toLowerCase())
      );
      setFiltered(searched);
    }
  }, [searchTerm, handymen]);

  return (
    <div className="w-full bg-background min-h-screen py-8 px-4">
      <div className="max-w-3xl mx-auto">
        <div className="mb-8">
          <h1 className="text-4xl font-bold text-foreground mb-2">
            Handymen Results
          </h1>
          <p className="text-muted-foreground mb-6">
            {profession && area
              ? `${filtered.length} ${filtered.length === 1 ? "professional" : "professionals"} found for ${profession} in ${area}`
              : `${filtered.length} ${filtered.length === 1 ? "professional" : "professionals"} available`}
          </p>

          <Input
            placeholder="Search handymen by name..."
            value={searchTerm}
            onChange={(e) => setSearchTerm(e.target.value)}
            className="w-full"
          />
        </div>

        {filtered.length === 0 ? (
          <Card className="text-center py-12">
            <CardContent>
              <p className="text-muted-foreground text-lg">
                {searchTerm ? "No handymen found matching your search" : "No handymen found"}
              </p>
            </CardContent>
          </Card>
        ) : (
          /* Handymen grid layout */
          <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
            {filtered.map((handyman) => (
              <Card
                key={handyman._id}
                className="hover:shadow-lg transition-shadow duration-300"
              >
                <CardHeader>
                  <div className="flex items-start justify-between gap-4">
                    <div className="flex-1">
                      <CardTitle className="text-lg text-foreground">
                        {handyman.firstName} {handyman.lastName}
                      </CardTitle>
                      <div className="flex items-center gap-2 mt-1">
                        <Briefcase className="w-4 h-4 text-muted-foreground" />
                        <span className="text-sm font-medium text-muted-foreground">
                          {handyman.profession}
                        </span>
                      </div>
                      <div className="flex items-center gap-2 mt-1">
                        <MapPin className="w-4 h-4 text-muted-foreground" />
                        <span className="text-sm text-muted-foreground">
                          {handyman.area}
                        </span>
                      </div>
                    </div>
                    {handyman.rating && (
                      <div className="flex items-center gap-1 bg-muted px-3 py-1 rounded-full">
                        <Star className="w-4 h-4 text-foreground fill-foreground" />
                        <span className="text-sm font-medium text-foreground">
                          {handyman.rating}
                        </span>
                      </div>
                    )}
                  </div>
                </CardHeader>
                <CardContent>
                  <p className="text-sm text-muted-foreground mb-4">
                    {handyman.bio || "Experienced professional with proven expertise"}
                  </p>
                  <div className="flex gap-2 text-xs text-muted-foreground border-t pt-4">
                    <span className="bg-muted px-2 py-1 rounded">
                      Completed: {handyman.completedJobs || 0}
                    </span>
                    <span className="bg-muted px-2 py-1 rounded">
                      Rate: ₹{handyman.hourlyRate || "Contact"}
                    </span>
                  </div>
                </CardContent>
              </Card>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
